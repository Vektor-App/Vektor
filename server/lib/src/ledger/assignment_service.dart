import 'dart:convert';

import 'package:vektor_core/vektor_core.dart';

import '../engine/feed_builder.dart';
import '../engine/period_calendar.dart';
import '../engine/savings_ledger.dart';
import '../engine/state_loader.dart';
import '../engine/user_state.dart';
import '../store/account_store.dart';
import '../store/debt_store.dart';
import '../store/duplicate_store.dart';
import '../store/exchange_store.dart';
import '../store/ledger_store.dart';
import '../store/period_store.dart';
import '../store/savings_store.dart';
import '../store/scoped_db.dart';
import '../store/settings_store.dart';
import '../store/shared_store.dart';
import 'payment_marker.dart';
import 'threshold.dart';
import 'transfer_matcher.dart';

/// Says what a transaction was for. Everything that changes this comes through
/// here, so the history has every decision (UC-14.5).
class AssignmentService {
  AssignmentService(this._clock, this._random);

  final Clock _clock;
  final RandomSource _random;

  /// Also takes the transaction out of the "review" queue.
  Future<void> assign(
    ScopedDb db,
    String transactionId,
    Assignment assignment,
  ) => _replace(db, transactionId, assignment);

  /// What the user has chosen for the transaction [id], which exists. A side of
  /// a transfer changes the whole of it. [otherAccountId] is the account of the
  /// side of an own transfer that is not visible, or the one that a deposit has
  /// left.
  Future<void> choose(
    ScopedDb db,
    String id,
    Assignment chosen, {
    String? otherAccountId,
  }) async {
    final transaction = (await findTransaction(db, id))!;
    final transfer = await findTransferOf(db, id);
    final was = await findAssignment(db, id);
    await checkModule(db, was);
    final assignment = withAnswerOf(was, chosen);

    if (!isSame(was, assignment)) await checkPair(db, was);

    if (!transaction.isCounted ||
        !canChange(was) ||
        await isDebtInArchive(db, id, was) ||
        await isExchangeInArchive(db, was) ||
        transfer != null && transfer.isWhole && !_isOfTransfer(assignment)) {
      throw DomainError.invalidPayload('payload.transactionId');
    }

    final canName = switch (assignment) {
      OwnTransfer() => true,
      ToSavings(:final isFromOutside) =>
        !isFromOutside && transaction.amount > 0,
      _ => false,
    };
    if (otherAccountId != null && !canName) {
      throw DomainError.invalidPayload('payload.otherAccountId');
    }

    await _checkPayment(db, id, was);
    if (was is PaymentPaid && !isSame(was, assignment)) {
      await _checkArchive(db, id);
    }

    if (_isOfTransfer(assignment)) {
      return _chooseTransfer(db, id, transfer, was, assignment, otherAccountId);
    }

    final isMeant = switch (assignment) {
      LargeOther() => transaction.amount < 0,
      OtherIncome() => transaction.amount > 0,
      // The plan is in the primary currency.
      PeopleUnexpected() || EventSpend() || PaymentPaid() =>
        transaction.amount < 0 && await _isPrimary(db, transaction.accountId),
      Debt() => await _isPrimary(db, transaction.accountId),
      Shared() || Settlement() || Exchange() => true,
      _ => false,
    };
    if (!isMeant) throw DomainError.invalidPayload('payload.assignment');

    if (isSame(was, assignment)) return;

    if (assignment is PaymentPaid) {
      // The payment would be unpaid until the account is back.
      if (!(await findAccount(db, transaction.accountId))!.isActive) {
        throw DomainError.invalidPayload('payload.transactionId');
      }

      return PaymentMarker(_clock, _random).pay(db, id, assignment);
    }

    if (assignment is EventSpend) await _checkEvent(db, assignment.itemId);
    if (assignment is Debt) await _checkDebt(db, id, assignment);
    if (assignment is Exchange) await _checkExchange(db, id, assignment);
    final entry = assignment.sharedRecordId == null
        ? null
        : await _checkShared(db, id, assignment);

    await _replace(db, id, assignment);

    if (entry != null) await setSharedLink(db, entry, id);

    if (assignment case Debt(:final recordId)) {
      await setDebtTransaction(db, recordId, id);
    }

    if (assignment case Exchange(:final exchangeId)) {
      await setExchangeSide(db, exchangeId, id);
    }
  }

  /// The record of a debt or of a shared expense would be deleted with another
  /// answer than [was], and nobody sees it while the module is off (UC-24).
  static Future<void> checkModule(ScopedDb db, Assignment? was) async {
    if (was is Debt && !(await loadSettings(db)).hasDebts) {
      throw DomainError.moduleDisabled(Module.debts);
    }

    if (was?.sharedRecordId case final id?) await _checkSharing(db, id);
  }

  static Future<void> _checkSharing(ScopedDb db, String recordId) async {
    final settings = await loadSettings(db);

    if (!settings.modules.contains(Module.sharedExpenses)) {
      throw DomainError.moduleDisabled(Module.sharedExpenses);
    }

    final entry = await findSharedEntry(db, recordId);
    if (entry == null) return;

    final pair = await db.requireMember(entry.pairId);
    if (pair.status == PairStatus.active) checkLedger(settings, pair.currency);
  }

  /// A ledger in the second currency is hidden while that module is off.
  static void checkLedger(Settings settings, String currency) {
    if (currency == settings.secondCurrency && !settings.hasSecondCurrency) {
      throw DomainError.moduleDisabled(Module.secondCurrency);
    }
  }

  /// The ledger of a broken pair can only be read: what a transaction was for
  /// in it stays.
  static Future<void> checkPair(ScopedDb db, Assignment? was) async {
    final id = was?.sharedRecordId;
    final entry = id == null ? null : await findSharedEntry(db, id);

    if (entry != null &&
        !entry.isDeleted &&
        (await db.requireMember(entry.pairId)).status != PairStatus.active) {
      throw const DomainError(DomainErrorCode.pairBroken);
    }
  }

  /// The record is there, and the money goes the same way as the transaction
  /// [id], in the same currency: what the other one has bought is no money of the
  /// user. It has no other transaction of the user. [id] is not in the archive
  /// when the record was not of the user before.
  static Future<SharedEntry> _checkShared(
    ScopedDb db,
    String id,
    Assignment assignment,
  ) async {
    final entry = await findSharedEntry(db, assignment.sharedRecordId!);

    if (entry == null ||
        entry.isDeleted ||
        entry.isSettlement != assignment is Settlement) {
      throw const DomainError(DomainErrorCode.notFound);
    }

    final link = await findSharedLink(db, entry.id);
    // One that says only what the account of the money was is none.
    final isNew =
        link == null || link.transactionId == null && link.amount == 0;

    if (isNew && await _isInArchive(db, id)) {
      throw DomainError.invalidPayload('payload.transactionId');
    }

    final linkedId = link?.transactionId;
    final isOfAnother =
        linkedId != null &&
        ((await findTransaction(db, linkedId))?.isCounted ?? false) &&
        isSame(await findAssignment(db, linkedId), assignment);
    final transaction = (await findTransaction(db, id))!;
    final isGiven = transaction.amount < 0;

    if (isOfAnother ||
        isGiven != (entry.payer == Payer.me) ||
        !isGiven && !entry.isSettlement ||
        !await isIn(db, transaction.accountId, entry.amount.currency)) {
      throw DomainError.invalidPayload('payload.assignment');
    }

    return entry;
  }

  /// The exchange is there and has this side, in the currency of the
  /// transaction. Of an archived account it is only one that was there before.
  static Future<void> _checkExchange(
    ScopedDb db,
    String id,
    Exchange chosen,
  ) async {
    final exchange = await findExchange(db, chosen.exchangeId);
    if (exchange == null) throw const DomainError(DomainErrorCode.notFound);

    final transaction = (await findTransaction(db, id))!;
    final (accountId, sideId) = transaction.amount < 0
        ? (exchange.fromAccount, exchange.fromId)
        : (exchange.toAccount, exchange.toId);

    if (sideId == null && await _isInArchive(db, id)) {
      throw DomainError.invalidPayload('payload.transactionId');
    }

    if (await _isPrimary(db, accountId) !=
        await _isPrimary(db, transaction.accountId)) {
      throw DomainError.invalidPayload('payload.assignment');
    }
  }

  /// Whether [assignment] is an exchange with an archived account: it cannot be
  /// taken apart until that is back, as with [isDebtInArchive].
  static Future<bool> isExchangeInArchive(
    ScopedDb db,
    Assignment? assignment,
  ) async {
    if (assignment is! Exchange) return false;

    final exchange = await findExchange(db, assignment.exchangeId);

    for (final id in [?exchange?.fromAccount, ?exchange?.toAccount]) {
      if (!(await findAccount(db, id))!.isActive) return true;
    }

    return false;
  }

  /// After a command: an exchange has both of its sides or is not there. The
  /// side that is left waits for the user, its money was moved; a hold only when
  /// it is large. While the module is off nobody sees the other side, so nothing
  /// is taken apart (UC-24).
  Future<void> leaveExchanges(ScopedDb db) async {
    final broken = await findBrokenExchanges(db);

    if (broken.isNotEmpty && !(await loadSettings(db)).hasSecondCurrency) {
      throw DomainError.moduleDisabled(Module.secondCurrency);
    }

    for (final id in broken) {
      final (:fromId, :toId, fromAccount: _, toAccount: _) =
          (await findExchange(db, id))!;
      await deleteExchange(db, id);

      for (final side in [?fromId, ?toId]) {
        final left = await findTransaction(db, side);
        if (left == null ||
            !left.isCounted ||
            !left.isPosted && !left.isHold ||
            !isSame(await findAssignment(db, side), Exchange(id))) {
          continue;
        }

        await _replace(db, side, null);

        if (!left.isHold || await _isLarge(db, left)) {
          await putInReview(db, [side], newId: _random.uuid());
        }
      }
    }
  }

  static Future<bool> _isLarge(ScopedDb db, StoredTransaction t) async =>
      isLarge(
        db,
        CurrencyRole.values.byName(
          (await findAccount(db, t.accountId))!.currencyRole,
        ),
        t.amount,
      );

  /// The record is there and is of this transaction. Of an archived account it is
  /// only one that was there before.
  static Future<void> _checkDebt(ScopedDb db, String id, Debt debt) async {
    final record = await findDebtRecord(db, debt.recordId);
    if (record == null) throw const DomainError(DomainErrorCode.notFound);

    if (record.transactionId == null && await _isInArchive(db, id)) {
      throw DomainError.invalidPayload('payload.transactionId');
    }

    if (record.kind.isGiven != (await findTransaction(db, id))!.amount < 0) {
      throw DomainError.invalidPayload('payload.assignment');
    }
  }

  /// Whether [assignment] is a debt of an archived account or person. The debt
  /// would be gone at once: with the account the transaction would still be for
  /// it until that is back (UC-25.1), the person would lose it without being
  /// shown (AC-132).
  static Future<bool> isDebtInArchive(
    ScopedDb db,
    String transactionId,
    Assignment? assignment,
  ) async =>
      assignment is Debt &&
      (await _isInArchive(db, transactionId) ||
          await isOfArchivedPerson(db, assignment.recordId));

  static Future<bool> _isInArchive(ScopedDb db, String transactionId) async {
    final transaction = (await findTransaction(db, transactionId))!;

    return !(await findAccount(db, transaction.accountId))!.isActive;
  }

  /// Whether the account is in [currency], also while its module is off.
  static Future<bool> isIn(
    ScopedDb db,
    String accountId,
    Currency currency,
  ) async {
    final settings = await loadSettings(db);

    return currency.code ==
        (await _isPrimary(db, accountId)
            ? settings.primaryCurrency
            : settings.secondCurrency);
  }

  static Future<bool> _isPrimary(ScopedDb db, String accountId) async =>
      (await findAccount(db, accountId))!.currencyRole ==
      CurrencyRole.primary.name;

  static Future<void> _checkEvent(ScopedDb db, String itemId) async {
    final state = await StateLoader.load(db);
    final isEvent = state?.planItems.any(
      (item) =>
          item.id == itemId &&
          !item.isArchived &&
          item.made.firstOrNull?.data is YearlyEvent,
    );

    if (isEvent != true) throw const DomainError(DomainErrorCode.notFound);
  }

  /// Undoes what the transaction was for. A transfer with both sides stays one
  /// between own accounts, and waits again if the user had decided about it in
  /// the queue. Anything else waits there again when it is large or was decided
  /// there, else it is everyday.
  Future<void> unassign(ScopedDb db, String transactionId) async {
    final was = await findAssignment(db, transactionId);
    await _checkPayment(db, transactionId, was);
    if (was is PaymentPaid) return undoPayment(db, transactionId);

    final transfer = await findTransferOf(db, transactionId);

    if (transfer != null && transfer.isWhole) {
      final isDecided = await isEventInReview(
        db,
        transactionId,
        status: 'reviewed',
      );
      final next = isDecided ? null : const OwnTransfer();
      if (!isSame(was, next)) await _replace(db, transactionId, next);

      return;
    }

    await _replace(db, transactionId, null);

    final transaction = (await findTransaction(db, transactionId))!;
    final account = (await findAccount(db, transaction.accountId))!;

    if (await isLarge(
      db,
      CurrencyRole.values.byName(account.currencyRole),
      transaction.amount,
    )) {
      await putInReview(db, [transactionId], newId: _random.uuid());
    }
  }

  /// The payments of closed periods stay paid.
  static Future<void> _checkPayment(
    ScopedDb db,
    String transactionId,
    Assignment? was,
  ) async {
    if (was is PaymentPaid && await hasPaidInClosedPeriod(db, transactionId)) {
      throw const DomainError(DomainErrorCode.closedPeriodsNotRewritten);
    }
  }

  /// What the transaction [id] of an archived account has paid stays paid until
  /// the account is restored: the money is spent in every number. A hold there
  /// does not count, so its payment is unpaid already.
  static Future<void> _checkArchive(ScopedDb db, String id) async {
    final accountId = (await findTransaction(db, id))!.accountId;
    if ((await findAccount(db, accountId))!.isActive) return;

    // The plan is in the primary currency.
    if ((await StateLoader.load(db))!.ignoredInArchive.contains(id)) return;

    throw DomainError(DomainErrorCode.accountArchived, {
      'accountId': accountId,
    });
  }

  /// Puts back what [transactionId] has taken out of a goal or the cushion. It
  /// waits in the "review" queue then, whatever its amount.
  Future<void> cancelWithdrawal(ScopedDb db, String transactionId) async {
    await _replace(db, transactionId, null);

    // A transfer with both sides is there already.
    if (await findTransferOf(db, transactionId) == null) {
      await putInReview(db, [transactionId], newId: _random.uuid());
    }
  }

  /// The transaction [id] is deleted: what it was for goes with it. A hold was
  /// for nothing. A payment of a closed period stays paid.
  Future<void> remove(ScopedDb db, String id, {required bool isHold}) async {
    final isClosed = await hasPaidInClosedPeriod(db, id);

    if (isHold && !isClosed && await findAssignment(db, id) != null) {
      return unassign(db, id);
    }

    await undoSavings(db, id);
    if (!isClosed) await deleteItemMarkOf(db, id);
  }

  /// The transaction [id] is a hold or its other side is one, and it goes
  /// without the other one, which moves its own money. That waits for the user
  /// then, a hold only when it is large, as before the two were joined. What the
  /// transfer has set aside or spent is taken back by the user first.
  Future<void> leaveTransfer(ScopedDb db, String id) async {
    final transfer = (await findTransferOf(db, id))!;
    final was = transfer.assignment;

    if (was is! OwnTransfer?) {
      throw DomainError.invalidPayload('payload.transactionId');
    }

    await deleteTransfer(db, transfer);
    for (final side in transfer.sides) {
      await _remember(db, side, was, null);
    }

    await resolveReviewItems(db, id);

    final other = transfer.sides.firstWhere((side) => side != id);
    final left = (await findTransaction(db, other))!;
    final account = (await findAccount(db, left.accountId))!;
    final role = CurrencyRole.values.byName(account.currencyRole);

    if (!left.isHold || await isLarge(db, role, left.amount)) {
      await putInReview(db, [other], newId: _random.uuid());
    }
  }

  /// What the possible duplicate [id] is for: that waits with it, and it has no
  /// assignment until then. Null when its record does not fit any more: it may be
  /// deleted, or the other one may have said who has paid.
  static Future<Assignment?> waitingPurpose(ScopedDb db, String id) async {
    final pairs = await findWaitingDuplicates(db, id);
    final purpose = pairs
        .where((pair) => pair.laterId == id)
        .firstOrNull
        ?.purpose
        ?.assignment;

    final error = await db.attempt(
      () async => switch (purpose) {
        Debt() => await _checkDebt(db, id, purpose),
        Exchange() => await _checkExchange(db, id, purpose),
        Shared() || Settlement() => await _checkShared(db, id, purpose!),
        _ => null,
      },
    );

    return error == null ? purpose : null;
  }

  /// Whether the transaction [id] can be on [accountId] with what it is for: a
  /// transfer keeps its two different accounts and that of its goals and the
  /// cushion, the plan is in the primary currency, and a shared record in that of
  /// its ledger.
  Future<bool> canMove(ScopedDb db, String id, String accountId) async {
    final transaction = (await findTransaction(db, id))!;
    final transfer = await findTransferOf(db, id);
    final assignment =
        await findAssignment(db, id) ?? await waitingPurpose(db, id);

    if (transfer == null && isPlain(assignment)) return true;

    if (assignment?.sharedRecordId case final recordId?) {
      final entry = (await findSharedEntry(db, recordId))!;

      return isIn(db, accountId, entry.amount.currency);
    }

    final from = (await findAccount(db, transaction.accountId))!;
    final to = (await findAccount(db, accountId))!;
    final others = [
      ?transfer?.otherAccountId,
      for (final side in transfer?.sides ?? const <String>[])
        if (side != id) (await findTransaction(db, side))!.accountId,
    ];

    if (from.currencyRole != to.currencyRole || others.contains(accountId)) {
      return false;
    }

    final targets = _targetsOf(assignment);
    if (targets.isEmpty) return true;

    final state = (await StateLoader.load(db))!;
    final today = state.timeZone.dateOf(_clock.now());

    return !targets
        .map((target) => SavingsLedger.accountOf(state, target, today))
        .contains(transaction.accountId);
  }

  /// The goals and the cushion follow the transfer of [id], which was corrected.
  /// [amount] is the new one, null when that is the old one.
  Future<void> follow(ScopedDb db, String id, {required Money? amount}) async {
    final transfer = await findTransferOf(db, id);
    final assignment = transfer?.assignment;

    if (assignment case ToSavings(:final splits, :final from)
        when amount != null) {
      // Only the user knows which part is another one.
      if (splits.length > 1) {
        throw const DomainError(DomainErrorCode.splitMismatch);
      }

      final [Split(:target)] = splits;
      final state = (await StateLoader.load(db))!;
      _checkUsed(state, _gone(state, [target]));

      await _replace(
        db,
        id,
        ToSavings([
          Split(target, Money(amount.minor.abs(), amount.currency)),
        ], from: from),
        otherAccountId: transfer!.otherAccountId,
        isByRule: transfer.isByRule,
      );
    }

    if (assignment is! FromGoal && assignment is! FromCushion) return;

    for (final side in transfer!.sides) {
      final spending = await findSpending(db, side);
      if (spending == null) continue;

      if (spending.amount != 0) {
        final state = (await StateLoader.load(db))!;
        _checkUsed(state, _gone(state, [spending.target]));
      }

      await _spend(db, side, assignment!, isCorrected: true);
    }
  }

  /// It is not `PaymentPaid` any more. What waited in the queue before waits
  /// again, what the user had marked as everyday stays so. Any other purpose has
  /// effects that may not fit any more: the user decides again.
  Future<void> undoPayment(ScopedDb db, String transactionId) async {
    await _checkArchive(db, transactionId);

    final before = await findPreviousAssignment(db, transactionId);
    final isEveryday = before is Everyday;

    await _replace(db, transactionId, isEveryday ? before : null);

    if (before != null && !isEveryday) {
      await putInReview(db, [transactionId], newId: _random.uuid());
    }
  }

  /// It is not the inflow of a payout any more, but what it was before.
  Future<void> undoPayout(ScopedDb db, String transactionId) async => _replace(
    db,
    transactionId,
    await findPreviousAssignment(db, transactionId),
  );

  /// Makes a transfer of the new transaction [id] and of [pairId], when there is
  /// one. Without [assignment] it waits for the user.
  Future<void> setTransfer(
    ScopedDb db,
    String id, {
    required String? pairId,
    required Assignment? assignment,
    required bool isByRule,
    required String? otherAccountId,
  }) => _replace(
    db,
    id,
    assignment,
    pairId: pairId,
    isByRule: isByRule,
    otherAccountId: otherAccountId,
    isChosen: false,
  );

  /// The transaction [id] is the second side of the transfer of [to], which
  /// keeps what it is for.
  Future<void> attach(ScopedDb db, String id, {required String to}) async {
    final transfer = (await findTransferOf(db, to))!;
    final was = await findAssignment(db, id);

    final assignment = switch (transfer.assignment) {
      // Both sides are visible now.
      ToSavings(:final splits, isFromOutside: true) => ToSavings(
        splits,
        from: MoneyOrigin.own,
      ),
      final other => other,
    };

    await _save(
      db,
      transfer.id,
      [...transfer.sides, id],
      assignment,
      isByRule: transfer.isByRule,
    );
    await _remember(db, to, transfer.assignment, assignment);
    await _remember(db, id, was, assignment);
    if (was is PaymentPaid) await deleteItemMarkOf(db, id);
  }

  /// Whether the user can change [assignment]. The other ones have records of
  /// their own.
  static bool canChange(Assignment? assignment) => switch (assignment) {
    null ||
    Everyday() ||
    PeopleUnexpected() ||
    LargeOther() ||
    EventSpend() ||
    OtherIncome() ||
    PaymentPaid() ||
    Debt() ||
    Exchange() ||
    Shared() ||
    Settlement() => true,
    _ => _isOfTransfer(assignment),
  };

  /// Whether [assignment] changes nothing but the balance and "can spend".
  static bool isPlain(Assignment? assignment) => switch (assignment) {
    null || Everyday() || LargeOther() || OtherIncome() => true,
    _ => false,
  };

  /// An app that does not ask where the money is from sends no answer: then the
  /// one of [was] stays in [chosen].
  static Assignment withAnswerOf(Assignment? was, Assignment chosen) =>
      switch ((was, chosen)) {
        (ToSavings(:final from), ToSavings(:final splits, from: null)) =>
          ToSavings(splits, from: from),
        _ => chosen,
      };

  static bool isSame(Assignment? a, Assignment? b) =>
      jsonEncode(a?.toJson()) == jsonEncode(b?.toJson());

  /// Whether the event of the transaction, with both sides of a transfer, has
  /// an item in the "review" queue.
  static Future<bool> isEventInReview(
    ScopedDb db,
    String transactionId, {
    String status = 'waiting',
  }) async {
    final transfer = await findTransferOf(db, transactionId);

    for (final side in transfer?.sides ?? [transactionId]) {
      if (await isInReview(db, side, status: status)) return true;
    }

    return false;
  }

  /// Money that stays with the user: the second side can come later.
  static bool _isOfTransfer(Assignment? assignment) => switch (assignment) {
    OwnTransfer() || ToSavings() || FromGoal() || FromCushion() => true,
    _ => false,
  };

  Future<void> _chooseTransfer(
    ScopedDb db,
    String id,
    StoredTransfer? transfer,
    Assignment? was,
    Assignment assignment,
    String? otherAccountId,
  ) async {
    final transaction = (await findTransaction(db, id))!;
    final account = (await findAccount(db, transaction.accountId))!;
    final role = CurrencyRole.values.byName(account.currencyRole);
    final state = (await StateLoader.load(db, role: role))!;
    final all = state.activeAccounts.expand(
      (account) => state.transactionsOf(account.id),
    );
    final own = all.where((t) => t.id == id).firstOrNull;

    // Of an archived account, or not counted until the user decides about it.
    if (own == null) throw DomainError.invalidPayload('payload.transactionId');

    if (assignment is! OwnTransfer && role != CurrencyRole.primary) {
      throw DomainError.invalidPayload('payload.assignment');
    }

    final sides = all.where((t) => (transfer?.sides ?? [id]).contains(t.id));
    final isDeposit = assignment is ToSavings;
    final isOutside = isDeposit && assignment.isFromOutside;
    final other = transfer != null && transfer.isWhole
        ? null
        : assignment is OwnTransfer || otherAccountId != null
        ? _checkOther(state, own, otherAccountId)
        : own.amount.isNegative == assignment is ToSavings
        ? _accountOf(state, assignment)
        : isDeposit && !isOutside
        // The user has named it before.
        ? transfer?.otherAccountId
        : null;

    if (isOutside && (own.amount.isNegative || sides.length > 1)) {
      throw DomainError.invalidPayload('payload.assignment');
    }

    if (assignment is! OwnTransfer) {
      _checkPots(state, own.amount, sides, assignment);
    }

    if (isSame(was, assignment) && transfer?.otherAccountId == other) return;

    // It can be there already, with another purpose of this one until now. But
    // money from outside that becomes own takes no expense along: the user says
    // so at the expense.
    final pair = transfer != null || isOutside
        ? null
        : TransferMatcher.pair(
            state,
            Transaction(
              id: id,
              accountId: own.accountId,
              amount: own.amount,
              source: own.source,
              occurredOn: own.occurredOn,
            ),
            otherAccountId: other,
            withOutside: assignment is OwnTransfer || assignment is ToSavings,
          );

    // The other side says more than "own transfer".
    if (assignment is OwnTransfer && pair?.transferId != null) {
      await attach(db, id, to: pair!.id);
      await takeOutOfReview(db, [id, pair.id], isDecided: true);

      return;
    }

    await _replace(
      db,
      id,
      pair != null &&
              assignment is ToSavings &&
              TransferMatcher.isFromOutside(state, pair)
          ? ToSavings(assignment.splits, from: MoneyOrigin.own)
          : assignment,
      pairId: pair?.id,
      otherAccountId: pair == null ? other : null,
    );
    await _spend(db, id, assignment);
  }

  static String _checkOther(UserState state, Transaction own, String? id) {
    if (id == null || id == own.accountId) {
      throw DomainError.invalidPayload('payload.otherAccountId');
    }

    if (!state.activeAccounts.any((account) => account.id == id)) {
      throw const DomainError(DomainErrorCode.notFound);
    }

    return id;
  }

  /// The money goes to the account of the goals and the cushion of
  /// [assignment], or from it, and all of it is split.
  void _checkPots(
    UserState state,
    Money amount,
    Iterable<Transaction> sides,
    Assignment assignment,
  ) {
    final isDeposit = assignment is ToSavings;

    if (assignment is ToSavings) {
      final splits = assignment.splits;

      if (splits.any((split) => split.amount.currency != state.currency)) {
        throw DomainError.invalidPayload('payload.assignment');
      }

      // The sum of the largest ones is beyond the range of Money.
      final sum = splits.fold(0, (sum, split) => sum + split.amount.minor);

      if (sum != amount.minor.abs()) {
        throw const DomainError(DomainErrorCode.splitMismatch);
      }
    }

    if (assignment case FromCushion(:final reason) when reason.trim().isEmpty) {
      throw const DomainError(DomainErrorCode.reasonRequired);
    }

    final account = _accountOf(state, assignment);

    for (final side in sides) {
      // Of a deposit the credit is on this account, of a spend the debit.
      final isOfPots = side.amount.isNegative != isDeposit;

      if ((side.accountId == account) != isOfPots) {
        throw DomainError.invalidPayload('payload.assignment');
      }
    }
  }

  /// The one account of the goals and the cushion of [assignment].
  String _accountOf(UserState state, Assignment assignment) {
    final today = state.timeZone.dateOf(_clock.now());
    final accounts = {
      for (final target in _targetsOf(assignment))
        SavingsLedger.accountOf(state, target, today) ??
            (throw const DomainError(DomainErrorCode.notFound)),
    };

    return accounts.length == 1
        ? accounts.single
        : throw DomainError.invalidPayload('payload.assignment');
  }

  static List<SavingsTarget> _targetsOf(Assignment? assignment) =>
      switch (assignment) {
        ToSavings(:final splits) => [for (final split in splits) split.target],
        FromGoal(:final goalId) => [SavingsTarget.goal(goalId)],
        FromCushion() => const [SavingsTarget.cushion],
        _ => const [],
      };

  /// Takes the money of a spend out of its goal or of the cushion: not more than
  /// was there on the day of the transaction and is there now. The rest is a
  /// large expense (UC-11). [isCorrected]: it has taken something already, and
  /// takes what it would have taken instead.
  Future<void> _spend(
    ScopedDb db,
    String id,
    Assignment assignment, {
    bool isCorrected = false,
  }) async {
    final (target, kind, reason) = switch (assignment) {
      FromGoal(:final goalId) => (SavingsTarget.goal(goalId), 'spent', null),
      FromCushion(:final reason) => (
        SavingsTarget.cushion,
        'withdrawal',
        reason,
      ),
      _ => (null, '', null),
    };
    if (target == null) return;

    if (isCorrected) {
      final nothing = Money(0, (await StateLoader.load(db))!.currency);
      await updateSpending(
        db,
        id,
        amount: nothing,
        was: nothing,
        at: _clock.now(),
      );
    }

    final state = (await StateLoader.load(db))!;
    final Transaction(:amount, :occurredAt, :occurredOn) = state.accounts
        .expand((account) => state.transactionsOf(account.id))
        .firstWhere((t) => t.id == id);
    final then = SavingsLedger.accumulated(
      state,
      target,
      before: dayAfter(occurredOn),
      withUndone: false,
    );
    final covered = [
      then.minor,
      SavingsLedger.accumulated(state, target).minor,
      amount.minor.abs(),
    ].reduce((a, b) => a < b ? a : b);

    final taken = Money(-covered, state.currency);
    final at = occurredAt ?? state.timeZone.startOf(occurredOn);
    final recoveryDate = assignment is FromCushion
        ? _recoveryDate(
            state,
            SavingsEvent(
              kind: SavingsEventKind.withdrawal,
              target: target,
              amount: taken,
              at: at,
              transactionId: id,
            ),
          )
        : null;

    if (isCorrected) {
      return updateSpending(
        db,
        id,
        amount: taken,
        was: then,
        recoveryDate: recoveryDate,
        at: at,
      );
    }

    await insertSavingsEvent(
      db,
      id: _random.uuid(),
      target: target,
      kind: kind,
      amount: taken,
      was: then,
      reason: reason,
      recoveryDate: recoveryDate,
      transactionId: id,
      at: at,
    );
  }

  /// When the cushion is full again after the [withdrawal], as it is expected
  /// now (UC-11). Null when it still is, and when that is too far away.
  LocalDate? _recoveryDate(UserState state, SavingsEvent withdrawal) {
    final cushion = state.planItems.firstWhere(
      (item) => item.deletedFrom == null && item.made.first.data is Cushion,
    );

    try {
      final SavingsView(:status, :forecast) = FeedBuilder.build(
        state.withPlanItem(cushion, withdrawal),
        _clock.now(),
      ).savings.firstWhere((view) => view.itemId == cushion.id);

      return status == SavingsStatus.recovering ? forecast?.usual : null;
    } on MoneyOutOfRange {
      // The feed has no numbers either.
      return null;
    }
  }

  /// Takes the effect of the transfer of [id] on the goals and the cushion
  /// away, before it gets [next] or is deleted. It is `savingsUsed` when what it
  /// has set aside is not there any more, or when what it has spent has no goal
  /// to go back to.
  Future<void> undoSavings(ScopedDb db, String id, {Assignment? next}) async {
    final transfer = await findTransferOf(db, id);
    if (transfer == null) return;

    final state = (await StateLoader.load(db))!;
    int partOf(Assignment? assignment, SavingsTarget target) =>
        switch (assignment) {
          ToSavings(:final splits) =>
            splits
                .where((split) => split.target == target)
                .fold(0, (sum, split) => sum + split.amount.minor),
          _ => 0,
        };
    final spending = {
      for (final side in transfer.sides)
        if (await findSpending(db, side) case final spending?
            // Nothing was there to take.
            when spending.amount != 0)
          side: spending,
    };
    final used = {
      if (transfer.assignment case ToSavings(:final splits))
        for (final Split(:target, :amount) in splits)
          if (SavingsLedger.accumulated(state, target).minor +
                  partOf(next, target) <
              amount.minor)
            target,
      ..._gone(state, spending.values.map((spending) => spending.target)),
    };
    _checkUsed(state, used);

    for (final MapEntry(key: side, value: (:target, :amount))
        in spending.entries) {
      await insertSavingsEvent(
        db,
        id: _random.uuid(),
        target: target,
        kind: 'cancel',
        amount: Money(-amount, state.currency),
        was: SavingsLedger.accumulated(state, target),
        transactionId: side,
        at: _clock.now(),
      );
    }
  }

  /// Those of [targets] that can neither get money nor give it back.
  Iterable<SavingsTarget> _gone(
    UserState state,
    Iterable<SavingsTarget> targets,
  ) {
    final today = state.timeZone.dateOf(_clock.now());

    return targets.where(
      (target) => SavingsLedger.accountOf(state, target, today) == null,
    );
  }

  static void _checkUsed(UserState state, Iterable<SavingsTarget> used) {
    if (used.isEmpty) return;

    throw DomainError(DomainErrorCode.savingsUsed, {
      'list': [
        for (final target in used)
          ?target.itemId ??
              state.planItems
                  .where((item) => item.made.firstOrNull?.data is Cushion)
                  .firstOrNull
                  ?.id,
      ],
    });
  }

  /// First the effect of the old assignment is removed, then the new one is
  /// set, on the transfer when there is one. [pairId] is the other side of the
  /// new transfer. [isChosen]: by the user.
  Future<void> _replace(
    ScopedDb db,
    String id,
    Assignment? assignment, {
    String? pairId,
    String? otherAccountId,
    bool isByRule = false,
    bool isChosen = true,
  }) async {
    final transfer =
        await findTransferOf(db, id) ??
        (pairId == null ? null : await findTransferOf(db, pairId));
    final sides = {...?transfer?.sides, id, ?pairId}.toList();
    final was = {
      for (final side in sides) side: await findAssignment(db, side),
    };

    if (transfer != null) {
      await undoSavings(db, transfer.sides.first, next: assignment);
    }

    if (sides.length == 2 || _isOfTransfer(assignment)) {
      await _save(
        db,
        transfer?.id ?? _random.uuid(),
        sides,
        assignment,
        isByRule: isByRule,
        otherAccountId: otherAccountId,
      );

      if (assignment == null) {
        await putInReview(db, sides, newId: _random.uuid());
      } else {
        await takeOutOfReview(db, sides, isDecided: isChosen);
      }
    } else {
      if (transfer != null) await deleteTransfer(db, transfer);
      await setAssignment(db, id, assignment);
    }

    for (final MapEntry(key: side, value: old) in was.entries) {
      await _remember(db, side, old, assignment);

      // Not when the mark has another transaction by now, or is of the payment
      // that this one pays instead.
      if (old is PaymentPaid && assignment is! PaymentPaid) {
        await deleteItemMarkOf(db, side);
      }
    }
  }

  Future<void> _save(
    ScopedDb db,
    String transferId,
    List<String> sides,
    Assignment? assignment, {
    required bool isByRule,
    String? otherAccountId,
  }) async {
    String? debitId;
    String? creditId;

    for (final side in sides) {
      if ((await findTransaction(db, side))!.amount < 0) {
        debitId = side;
      } else {
        creditId = side;
      }
    }

    await saveTransfer(
      db,
      StoredTransfer(
        id: transferId,
        debitId: debitId,
        creditId: creditId,
        assignment: assignment,
        isByRule: isByRule,
        otherAccountId: otherAccountId,
      ),
    );
  }

  Future<void> _remember(
    ScopedDb db,
    String transactionId,
    Assignment? was,
    Assignment? became,
  ) async {
    if (isSame(was, became)) return;

    await insertTransactionHistory(
      db,
      id: _random.uuid(),
      transactionId: transactionId,
      at: _clock.now(),
      field: 'assignment',
      was: was?.toJson(),
      became: became?.toJson(),
    );
  }
}
