import 'package:vektor_core/vektor_core.dart';

import '../engine/purchase.dart';
import '../engine/state_loader.dart';
import '../engine/user_state.dart';
import '../store/account_store.dart';
import '../store/debt_store.dart';
import '../store/duplicate_store.dart';
import '../store/ledger_store.dart';
import '../store/scoped_db.dart';
import '../store/shared_store.dart';
import 'assignment_service.dart';
import 'duplicate_matcher.dart';
import 'ingestor.dart';

/// What the user says about possible duplicates and holds (UC-18).
class DuplicateService {
  DuplicateService(this._clock, this._random)
    : _assignments = AssignmentService(_clock, _random),
      _ingestor = Ingestor(_clock, _random);

  final Clock _clock;
  final RandomSource _random;
  final AssignmentService _assignments;
  final Ingestor _ingestor;

  Future<void> resolve(
    ScopedDb db,
    String itemId,
    DuplicateDecision decision,
  ) async {
    final item = await findDuplicate(db, itemId);
    if (item == null) throw const DomainError(DomainErrorCode.notFound);

    if (item.status != 'waiting') {
      throw const DomainError(DomainErrorCode.alreadyReviewed);
    }

    final (:laterId, :firstId, :purpose, id: _, status: _) = item;
    await setReviewed(db, itemId);

    if (decision == DuplicateDecision.different) {
      return _separate(db, laterId, firstId, purpose: purpose);
    }

    await moveMerged(db, from: laterId, to: firstId);
    await setMergedInto(db, laterId, firstId);
    await _combine(db, firstId);

    // What was said about the first one stays.
    final said = await findAssignment(db, firstId);
    final isGiven =
        purpose != null &&
        said == null &&
        await db.attempt(
              () => _assignments.choose(
                db,
                firstId,
                purpose.assignment,
                otherAccountId: purpose.otherAccountId,
              ),
            ) ==
            null;

    // The person still owes the money, unless the first one says the same.
    if (purpose?.assignment case Debt(:final recordId)
        when !isGiven &&
            !(said is Debt && await isSameDebt(db, recordId, said.recordId))) {
      await setDebtTransaction(db, recordId, null);
    }

    // The same with a ledger: the purchase was shared anyway.
    if (purpose?.assignment.sharedRecordId case final recordId?
        when !isGiven && !await _isSameEntry(db, recordId, said)) {
      await clearSharedLink(db, recordId);
    }

    // The user has already said that it is everyday.
    if (purpose == null &&
        await isInReview(db, firstId) &&
        await findTransferOf(db, firstId) == null &&
        await hasEverydayEntry(db, firstId)) {
      await _assignments.assign(db, firstId, const Everyday());
    }

    await _offerAgain(db, firstId);
  }

  /// Whether both are a purchase, or both a settlement, with one joint payer.
  static Future<bool> _isSameEntry(
    ScopedDb db,
    String id,
    Assignment? said,
  ) async {
    final otherId = said?.sharedRecordId;
    final entry = await findSharedEntry(db, id);
    final other = otherId == null ? null : await findSharedEntry(db, otherId);

    return entry?.pairId == other?.pairId &&
        entry?.isSettlement == other?.isSettlement;
  }

  /// Each one is for what it was before the merge. When that cannot be put back,
  /// the first one stays as it is and the other one waits in the review.
  Future<void> unmerge(ScopedDb db, String id) async {
    if (await findTransaction(db, id) == null) {
      throw const DomainError(DomainErrorCode.notFound);
    }

    final firstId = await findMergedInto(db, id);

    if (firstId == null) {
      throw const DomainError(DomainErrorCode.alreadyReviewed);
    }

    final merge = await findMerge(db, laterId: id, firstId: firstId);

    Future<void> takeApart({required bool isAsked}) async {
      if (merge.isGiven && !isAsked) await _assignments.unassign(db, firstId);

      await setMergedInto(db, id, null);
      await _combine(db, id);
      await _combine(db, firstId);
      await dismissPair(db, id, firstId, at: _clock.now());
      await (isAsked
          ? _ingestor.settle(db, id, isAsked: true)
          : _ingestor.settle(db, id, purpose: merge.purpose, isStrict: true));
      await _offerAgain(db, firstId);
    }

    final isAsked =
        merge.isGiven && merge.isChanged ||
        merge.isGiven && await _isClosed(db, firstId) ||
        (merge.isGiven || merge.purpose != null) && await _isClosed(db, id) ||
        await db.attempt(() => takeApart(isAsked: false)) != null;
    if (isAsked) await takeApart(isAsked: true);
  }

  /// Whether the transaction is of a period that is closed.
  static Future<bool> _isClosed(ScopedDb db, String id) async {
    final state = await _stateOf(db, id);
    final start = state.openPeriod?.start;
    final transaction = state.transactions.firstWhere((t) => t.id == id);

    return start != null && transaction.occurredOn.compareTo(start) < 0;
  }

  Future<void> resolveHold(
    ScopedDb db,
    String id,
    HoldDecision decision,
  ) async {
    final hold = await findTransaction(db, id);
    if (hold == null) throw const DomainError(DomainErrorCode.notFound);

    if (!hold.isHold) throw const DomainError(DomainErrorCode.alreadyReviewed);

    if (decision == HoldDecision.keep) {
      return keepHold(db, id, at: _clock.now());
    }

    final assignment = await findAssignment(db, id);
    final transfer = await findTransferOf(db, id);

    if (assignment is Payout) {
      throw const DomainError(DomainErrorCode.payoutLinked);
    }

    if (!hold.isCounted || !AssignmentService.canChange(assignment)) {
      throw DomainError.invalidPayload('payload.transactionId');
    }

    if (transfer != null && transfer.isWhole) {
      await _assignments.leaveTransfer(db, id);
    } else if (transfer != null || assignment is PaymentPaid) {
      await _assignments.unassign(db, id);
    }

    await cancelHold(db, id);

    for (final merged in await findHoldsOf(db, id)) {
      await cancelHold(db, merged);
    }

    await resolveReviewItems(db, id);
    await _ingestor.release(db, id);
  }

  /// The two are not one, so each of them can be the same as another one.
  Future<void> _separate(
    ScopedDb db,
    String laterId,
    String firstId, {
    Purpose? purpose,
  }) async {
    await dismissPair(db, laterId, firstId, at: _clock.now());
    await _ingestor.settle(db, laterId, purpose: purpose);
    await _offerAgain(db, firstId);
  }

  /// One that came while another was in its place can be the same as [id].
  Future<void> _offerAgain(ScopedDb db, String id) async {
    final state = await _stateOf(db, id);
    final first = state.transactions.firstWhere((t) => t.id == id);
    final counted = state.transactionsOf(first.accountId);
    if (!counted.any((t) => t.id == id)) return;

    // Only one without a purpose can wait for the user.
    String? matchOf(Transaction t, {List<Transaction>? among}) =>
        t.discrepancyOf == null && t.assignment == null && t.transferId == null
        ? (DuplicateMatcher.holdFor(state, t, among: among) ??
                  DuplicateMatcher.corrected(state, t, among: among) ??
                  DuplicateMatcher.candidate(state, t, among: among))
              ?.id
        : null;
    bool isLater(Transaction t) =>
        matchOf(t, among: [first]) == id && !state.isAwaited(t);
    final later = counted.where(isLater).firstOrNull ?? first;
    final firstId = later.id != id
        ? id
        : state.isAwaited(first)
        ? null
        : matchOf(first);
    if (firstId == null) return;

    await resolveReviewItems(db, later.id);
    await insertDuplicate(
      db,
      id: _random.uuid(),
      laterId: later.id,
      firstId: firstId,
      purpose: null,
    );
  }

  /// Writes what the records of [firstId] say together, and what it says itself.
  Future<void> _combine(ScopedDb db, String firstId) async {
    final state = await _stateOf(db, firstId);
    final counted = state.transactions.firstWhere((t) => t.id == firstId);
    // What still waits for the user says nothing here.
    final purchase = Purchase(counted, [
      for (final record in state.transactions)
        if (record.mergedInto == firstId) record.own,
    ]);
    final own = purchase.first;
    final (amount, status) = (purchase.amount, purchase.status);

    if (amount != counted.amount) {
      // Its parts, or what it has taken from a goal, are of the old amount.
      if (counted.transferId != null) {
        throw const DomainError(DomainErrorCode.splitMismatch);
      }

      await insertTransactionHistory(
        db,
        id: _random.uuid(),
        transactionId: firstId,
        at: _clock.now(),
        field: 'amount',
        was: counted.amount.toJson(),
        became: amount.toJson(),
      );
    }

    await setMerged(
      db,
      firstId,
      amount: amount.minor,
      status: status.name,
      ownAmount: amount == own.amount ? null : own.amount.minor,
      ownStatus: status == own.status ? null : own.status.name,
    );
  }

  static Future<UserState> _stateOf(ScopedDb db, String transactionId) async {
    final transaction = (await findTransaction(db, transactionId))!;
    final account = (await findAccount(db, transaction.accountId))!;

    return (await StateLoader.load(
      db,
      role: CurrencyRole.values.byName(account.currencyRole),
    ))!;
  }
}
