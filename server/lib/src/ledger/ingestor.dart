import 'package:vektor_core/vektor_core.dart';

import '../engine/balance_calculator.dart';
import '../engine/savings_ledger.dart';
import '../engine/state_loader.dart';
import '../engine/time_zone.dart';
import '../engine/user_state.dart';
import '../store/account_store.dart';
import '../store/duplicate_store.dart';
import '../store/ledger_store.dart';
import '../store/savings_store.dart';
import '../store/scoped_db.dart';
import 'assignment_service.dart';
import 'discrepancy_resolver.dart';
import 'duplicate_matcher.dart';
import 'threshold.dart';
import 'transfer_matcher.dart';
import 'transfer_rules.dart';

/// A transaction to record. The account is active and [amount] is in its
/// currency.
class Incoming {
  const Incoming({
    required this.accountId,
    required this.currencyRole,
    required this.amount,
    required this.occurredAt,
    required this.source,
    this.sourceRef,
    this.notificationKey,
    this.merchant,
    this.isHold = false,
    this.deviceId,
    this.enteredId,
    this.intent,
    this.purpose,
  });

  final String accountId;
  final CurrencyRole currencyRole;
  final Money amount;
  final DateTime occurredAt;
  final BalanceSource source;

  /// What it was made from, for example a notification: that is recorded once.
  final String? sourceRef;
  final String? notificationKey;
  final String? merchant;
  final bool isHold;

  /// The phone that caught the notification.
  final String? deviceId;

  /// The transaction that was entered by hand instead of it.
  final String? enteredId;

  /// What the user chose. Null when it was not entered by hand: then the
  /// threshold decides.
  final EntryIntent? intent;

  /// The user also said what it was for.
  final Purpose? purpose;
}

/// A balance to record, under the same conditions.
class IncomingSnapshot {
  const IncomingSnapshot({
    required this.accountId,
    required this.currencyRole,
    required this.amount,
    required this.kind,
    required this.at,
    required this.source,
    this.transactionId,
  });

  final String accountId;
  final CurrencyRole currencyRole;
  final Money amount;
  final BalanceKind kind;
  final DateTime at;
  final BalanceSource source;

  /// The transaction that it came with and already has in it.
  final String? transactionId;
}

/// Everything that changes a balance comes through here, in the order of the
/// spec (UC-18.6).
class Ingestor {
  Ingestor(this._clock, this._random)
    : _assignments = AssignmentService(_clock, _random);

  final Clock _clock;
  final RandomSource _random;
  final AssignmentService _assignments;

  /// Returns the id of the transaction, the old one if it is known.
  Future<String> recordTransaction(ScopedDb db, Incoming incoming) async {
    if (incoming.sourceRef case final sourceRef?) {
      final known = await findTransactionBySource(db, sourceRef);
      if (known != null) return known;
    }

    final state = (await StateLoader.load(db, role: incoming.currencyRole))!;
    final occurredAt = _momentOf(
      state,
      incoming.accountId,
      incoming.occurredAt,
      incoming.source,
    );
    final transaction = Transaction(
      id: _random.uuid(),
      accountId: incoming.accountId,
      amount: incoming.amount,
      source: incoming.source,
      occurredAt: occurredAt,
      occurredOn: state.timeZone.dateOf(occurredAt),
      status: incoming.isHold
          ? TransactionStatus.hold
          : TransactionStatus.posted,
      notificationKey: incoming.notificationKey,
      deviceId: incoming.deviceId,
      recordedRev: state.rev,
    );
    final isOfOutside = await _fitsOnlyOutside(db, state, transaction);
    final isForReview = switch (incoming.intent) {
      EntryIntent.everyday => false,
      EntryIntent.review => true,
      null =>
        isOfOutside ||
            await isLarge(db, incoming.currencyRole, incoming.amount.minor),
    };

    await insertTransaction(
      db,
      id: transaction.id,
      accountId: transaction.accountId,
      amount: transaction.amount.minor,
      occurredAt: occurredAt,
      occurredOn: '${transaction.occurredOn}',
      source: incoming.source.name,
      sourceRef: incoming.sourceRef,
      notificationKey: incoming.notificationKey,
      deviceId: incoming.deviceId,
      merchant: incoming.merchant,
      isHold: incoming.isHold,
      kind: isForReview ? 'large' : 'everyday',
    );

    await _apply(
      db,
      state,
      transaction,
      incoming.currencyRole,
      isForReview: isForReview,
      purpose: incoming.purpose,
      enteredId: incoming.enteredId,
    );

    return transaction.id;
  }

  /// The rest of the rules for [transaction], which is recorded and does not
  /// count yet in [state]. A possible duplicate waits: the rules after that are
  /// for one that counts.
  Future<void> _apply(
    ScopedDb db,
    UserState state,
    Transaction transaction,
    CurrencyRole role, {
    required bool isForReview,
    required Purpose? purpose,
    String? enteredId,
  }) async {
    final first =
        state
            .transactionsOf(transaction.accountId)
            .where((t) => state.purchaseOf(t).has(enteredId))
            .firstOrNull ??
        DuplicateMatcher.holdFor(state, transaction) ??
        DuplicateMatcher.candidate(state, transaction) ??
        _decided(
          state,
          transaction,
          isLabelled: isForReview || purpose != null,
        );
    Future<void> choose() => _assignments.choose(
      db,
      transaction.id,
      purpose!.assignment,
      otherAccountId: purpose.otherAccountId,
    );

    if (first != null) {
      if (purpose != null) {
        final error = await db.attempt(choose, isTrial: true);
        if (error != null) throw error;
      }

      await insertDuplicate(
        db,
        id: _random.uuid(),
        laterId: transaction.id,
        firstId: first.id,
        purpose: purpose,
      );

      return;
    }

    if (purpose == null &&
        (await _fitsOnlyOutside(db, state, transaction) ||
            !await _joinTransfer(
              db,
              state,
              transaction,
              role,
              // An entry by hand is for the review or everyday, as the user said.
              isEveryday:
                  !isForReview && transaction.source == BalanceSource.manual,
            )) &&
        isForReview) {
      await insertReviewItem(
        db,
        id: _random.uuid(),
        kind: ReviewItemKind.large.name,
        transactionId: transaction.id,
      );
    }

    if (purpose != null) await choose();
  }

  /// Writes what is left of the unknown transactions after a command has changed
  /// something, see [DiscrepancyResolver.resolve].
  Future<void> resolveUnknown(ScopedDb db) async {
    for (final name in await findUnknownRoles(db)) {
      final role = CurrencyRole.values.byName(name);
      final state = await StateLoader.load(db, role: role);
      if (state == null) continue;

      final threshold = await loadThreshold(db, role);
      final resolved = DiscrepancyResolver.resolve(state, threshold: threshold);

      for (final (:snapshot, :first, :unknown, :rest) in resolved) {
        for (final MapEntry(key: t, value: left) in unknown.entries) {
          // It can wait again after the answer was undone.
          final isDone =
              left.minor != 0 ||
              !state.reviewItems.any((item) => item.transactionId == t.id);
          if (left == t.amount && isDone) continue;

          await _setRemaining(db, state, t, left, isFirst: t == first);
        }

        if (rest.minor != 0) {
          await _insertUnknown(db, snapshot, rest, state.timeZone);
        }
      }
    }
  }

  Future<void> _setRemaining(
    ScopedDb db,
    UserState state,
    Transaction unknown,
    Money left, {
    required bool isFirst,
  }) async {
    final isDecided = unknown.assignment != null;
    await setRemaining(
      db,
      unknown.id,
      left.minor,
      // Until the user decides, another one is only what is left now.
      isWhole: !isFirst && !isDecided && left.minor != 0,
    );

    if (isDecided) {
      await insertTransactionHistory(
        db,
        id: _random.uuid(),
        transactionId: unknown.id,
        at: _clock.now(),
        field: 'amount',
        was: unknown.amount.toJson(),
        became: left.toJson(),
      );
    } else if (left.minor != 0 &&
        !state.reviewItems.any((item) => item.transactionId == unknown.id)) {
      await _askAbout(db, unknown.id);
    }
  }

  Future<void> _insertUnknown(
    ScopedDb db,
    BalanceSnapshot snapshot,
    Money difference,
    TimeZone timeZone,
  ) async {
    final id = _random.uuid();
    await insertTransaction(
      db,
      id: id,
      accountId: snapshot.accountId,
      amount: difference.minor,
      occurredAt: snapshot.moment.at,
      occurredOn: '${timeZone.dateOf(snapshot.moment.at)}',
      source: snapshot.source.name,
      kind: 'discrepancy',
      discrepancyOf: snapshot.id,
    );
    await _askAbout(db, id);
  }

  Future<void> _askAbout(ScopedDb db, String unknownId) => insertReviewItem(
    db,
    id: _random.uuid(),
    kind: ReviewItemKind.discrepancy.name,
    transactionId: unknownId,
  );

  /// The records that are not in the calculation for [snapshot], see
  /// [BalanceSnapshot.unseen]. Of the merged ones, which only become more, those
  /// in an earlier balance are left out: they are in none after it.
  static Map<String, String> _unseenBy(
    UserState state,
    BalanceSnapshot snapshot,
  ) {
    final uncounted = state.uncountedOf(snapshot.accountId);
    final others = state.snapshots.where(
      (other) => other.accountId == snapshot.accountId,
    );

    return {
      for (final t in state.transactions)
        if (t.accountId == snapshot.accountId &&
            t.discrepancyOf == null &&
            !t.isCancelled &&
            !t.isDeleted)
          if (!BalanceCalculator.isIncluded(state, snapshot, t))
            t.id: t.id
          else if (uncounted[t.id] case final instead?
              when t.mergedInto == null ||
                  !others.any(
                    (other) => BalanceCalculator.isIncluded(state, other, t),
                  ))
            t.id: instead,
    };
  }

  /// The unknown transaction of a balance that the user has already decided
  /// about, when [late] can be the same. One without a purpose does not change
  /// a transfer.
  static Transaction? _decided(
    UserState state,
    Transaction late, {
    required bool isLabelled,
  }) {
    final unknown = DiscrepancyResolver.decidedArrival(state, late);

    return isLabelled || unknown?.amount == late.amount ? unknown : null;
  }

  /// The rules for a transaction that was a possible duplicate, or merged, and
  /// is not any more. Those of [next] have their turn after it.
  Future<void> settle(
    ScopedDb db,
    String id, {
    Purpose? purpose,
    Set<String> next = const {},
  }) async {
    final stored = (await findTransaction(db, id))!;
    final account = (await findAccount(db, stored.accountId))!;
    final role = CurrencyRole.values.byName(account.currencyRole);
    final state = (await StateLoader.load(db, role: role, without: next))!;
    final transaction = state
        .transactionsOf(stored.accountId)
        .where((t) => t.id == id)
        .firstOrNull;
    // A cancelled hold.
    if (transaction == null) return;

    Future<void> apply({required bool isForReview, Purpose? purpose}) => _apply(
      db,
      state,
      transaction,
      role,
      isForReview: isForReview,
      purpose: purpose,
    );
    final isForReview =
        stored.kind == 'large' ||
        !stored.isManual && await _fitsOnlyOutside(db, state, transaction);

    if (purpose == null) return apply(isForReview: isForReview);

    final error = await db.attempt(
      () => apply(isForReview: isForReview, purpose: purpose),
    );
    // Then the user has to say it again.
    if (error != null) await apply(isForReview: true);
  }

  /// The transaction was corrected or is gone: what may be the same as it is
  /// compared again.
  Future<void> release(ScopedDb db, String id, {bool isGone = false}) async {
    final pairs = await findWaitingDuplicates(db, id);

    final instead = pairs.where((pair) => pair.firstId == id).firstOrNull;

    if (isGone && instead != null) {
      await takePlace(db, instead.laterId, goneId: id);
    }

    for (final pair in pairs) {
      await setResolved(db, pair.id);
    }

    final next = {for (final pair in pairs) pair.laterId};

    for (final (:laterId, :purpose, id: _, status: _, firstId: _) in pairs) {
      next.remove(laterId);

      await settle(db, laterId, purpose: purpose, next: next);
    }
  }

  /// Whether the only other side of the debit [t] is money that is not from an
  /// own account, as the user has said. Then only the user can join the two, and
  /// a rule must not set the same amount aside again.
  static Future<bool> _fitsOnlyOutside(
    ScopedDb db,
    UserState state,
    Transaction t,
  ) async {
    if (!t.amount.isNegative ||
        TransferMatcher.pair(state, t, withOutside: true) == null) {
      return false;
    }

    final apart = await _keptApart(db, t);

    return TransferMatcher.pair(state, t, apart: apart) == null &&
        TransferMatcher.pair(state, t, apart: apart, withOutside: true) != null;
  }

  static Future<Set<(String, LocalDate)>> _keptApart(
    ScopedDb db,
    Transaction t,
  ) => findKeptApart(
    db,
    accountId: t.accountId,
    amount: t.amount.minor,
    occurredOn: '${t.occurredOn}',
  );

  /// Whether [t], which is not in [state] yet, is a side of a transfer: with the
  /// other side, or by a rule. A transfer is one event, the rules and the
  /// threshold are for the whole of it. [isEveryday]: the user says so.
  Future<bool> _joinTransfer(
    ScopedDb db,
    UserState state,
    Transaction t,
    CurrencyRole role, {
    required bool isEveryday,
  }) async {
    final apart = await _keptApart(db, t);
    // The user has deleted the transfer of an expense and calls it everyday
    // spending: that is stronger than a rule.
    final isSpent = isEveryday && t.amount.isNegative;
    var pair = TransferMatcher.pair(state, t, apart: apart);

    // What the user has answered in the review is stronger than a rule: another
    // expense is the other side then, or none.
    if (pair != null && TransferMatcher.isAnsweredEveryday(pair)) {
      final other = TransferMatcher.pair(
        state,
        t,
        apart: apart,
        withoutEveryday: true,
      );

      if (await _ruleFor(db, state, t, pair, role) != null ||
          other != null && await _matching(db, state, t, other, role) != null) {
        pair = other;
      }
    }

    if (pair?.transferId != null) {
      final transfer = (await findTransferOf(db, pair!.id))!;

      if (isSpent &&
          transfer.isByRule &&
          apart.contains((pair.accountId, pair.occurredOn))) {
        return false;
      }

      if (!transfer.isByRule || !await _chooseAgain(db, state, t, pair, role)) {
        await _assignments.attach(db, t.id, to: pair.id);
      }

      return true;
    }

    var rule = await _ruleFor(db, state, t, pair, role);

    if (pair == null && rule != null) {
      final to = rule.toAccountId;
      if (isSpent && apart.any((side) => side.$1 == to)) return false;

      // For a rule it is a transfer, also when the user has kept its sides apart:
      // the money must not count on both of them.
      pair = TransferMatcher.pair(
        state,
        t,
        otherAccountId: t.amount.isNegative ? rule.toAccountId : null,
        withoutEveryday: true,
      );
      if (pair != null && await _isCalledEveryday(db, state, pair)) pair = null;
      if (pair != null) rule = await _ruleFor(db, state, t, pair, role);
      if (rule == null) return false;
    }

    if (pair == null && rule == null) return false;

    final accounts = {t.accountId, ?pair?.accountId};
    final waits =
        rule == null &&
        state.activeAccounts.any(
          (account) =>
              accounts.contains(account.id) &&
              account.type == AccountType.savings,
        ) &&
        await isLarge(db, role, t.amount.minor);

    await _assignments.setTransfer(
      db,
      t.id,
      pairId: pair?.id,
      assignment: rule != null
          ? ToSavings([Split(rule.target, rule.amount)])
          : waits
          ? null
          : const OwnTransfer(),
      isByRule: rule != null,
      otherAccountId: rule != null && t.amount.isNegative
          ? rule.toAccountId
          : null,
    );

    return true;
  }

  /// The expense [t] is the second side of the transfer of [credit], which a rule
  /// for any account has set aside: one that names its account goes before that.
  /// False when there is none, or when the money is spent already.
  Future<bool> _chooseAgain(
    ScopedDb db,
    UserState state,
    Transaction t,
    Transaction credit,
    CurrencyRole role,
  ) async {
    final rule = await _matching(db, state, t, credit, role);
    if (!t.amount.isNegative || rule?.fromAccountId == null) return false;

    try {
      await _assignments.setTransfer(
        db,
        t.id,
        pairId: credit.id,
        assignment: ToSavings([Split(rule!.target, rule.amount)]),
        isByRule: true,
        otherAccountId: null,
      );

      return true;
    } on DomainError catch (error) {
      if (error.code == DomainErrorCode.savingsUsed) return false;

      rethrow;
    }
  }

  /// Entered by hand as such, also when it is merged into the word of the bank,
  /// or called so in the review.
  Future<bool> _isCalledEveryday(
    ScopedDb db,
    UserState state,
    Transaction t,
  ) async {
    if (!t.amount.isNegative) return false;

    if (t.assignment != null) return t.assignment is Everyday;

    for (final Transaction(:id) in state.purchaseOf(t).records) {
      final stored = (await findTransaction(db, id))!;
      if (stored.isManual && stored.kind == 'everyday') return true;
    }

    return false;
  }

  /// Applied only once: not after its assignment was cancelled.
  Future<TransferRule?> _ruleFor(
    ScopedDb db,
    UserState state,
    Transaction t,
    Transaction? pair,
    CurrencyRole role,
  ) async {
    final rule = await _matching(db, state, t, pair, role);

    return rule != null && pair != null && await wasSetAside(db, pair.id)
        ? null
        : rule;
  }

  Future<TransferRule?> _matching(
    ScopedDb db,
    UserState state,
    Transaction t,
    Transaction? pair,
    CurrencyRole role,
  ) async {
    if (role != CurrencyRole.primary) return null;

    final today = state.timeZone.dateOf(_clock.now());

    return TransferRules.match(
      [
        for (final (:rule, id: _) in await loadTransferRules(
          db,
          state.currency,
        ))
          // The goal may be gone or on another account by now.
          if (SavingsLedger.accountOf(state, rule.target, today) ==
              rule.toAccountId)
            rule,
      ],
      debit: t.amount.isNegative ? t : pair,
      credit: t.amount.isNegative ? pair : t,
    );
  }

  Future<void> recordSnapshot(ScopedDb db, IncomingSnapshot incoming) async {
    final state = (await StateLoader.load(db, role: incoming.currencyRole))!;
    if (_isRepeated(state, incoming)) return;

    final at = _momentOf(
      state,
      incoming.accountId,
      incoming.at,
      incoming.source,
    );
    final now = _clock.now();
    final snapshot = BalanceSnapshot(
      id: _random.uuid(),
      accountId: incoming.accountId,
      amount: incoming.amount,
      isPosted: incoming.kind == BalanceKind.posted,
      source: incoming.source,
      moment: SnapshotMoment(at, 1),
      recordedAt: now,
    );

    await insertSnapshot(
      db,
      id: snapshot.id,
      accountId: snapshot.accountId,
      amount: snapshot.amount.minor,
      kind: incoming.kind.name,
      source: incoming.source.name,
      at: at,
      recordedAt: now,
      transactionId: incoming.transactionId,
      // Another one is not compared with anything.
      unseen: DiscrepancyResolver.isFreshest(state, snapshot)
          ? _unseenBy(state, snapshot)
          : const {},
    );

    final difference = _compare(state, snapshot);

    // A small one needs no transaction: everyday spending is computed from the
    // balances.
    if (difference != null &&
        difference.minor != 0 &&
        await isLarge(db, incoming.currencyRole, difference.minor)) {
      await _insertUnknown(db, snapshot, difference, state.timeZone);
    }
  }

  /// The same message on the other phone of the user says nothing new, and it
  /// can come after later ones.
  static bool _isRepeated(UserState state, IncomingSnapshot incoming) {
    final purchase = state
        .transactionsOf(incoming.accountId)
        .map(state.purchaseOf)
        .where((purchase) => purchase.has(incoming.transactionId))
        .firstOrNull;
    if (purchase == null || incoming.transactionId == null) return false;

    final phone = purchase.records
        .firstWhere((record) => record.id == incoming.transactionId)
        .deviceId;

    return state.snapshots.any(
      (snapshot) =>
          snapshot.amount == incoming.amount &&
          snapshot.isPosted == (incoming.kind == BalanceKind.posted) &&
          purchase.records.any(
            (record) =>
                record.id == snapshot.transactionId && record.deviceId != phone,
          ),
    );
  }

  /// Two notifications can have the same time: the second one is after the
  /// balance of the first.
  DateTime _momentOf(
    UserState state,
    String ofAccount,
    DateTime moment,
    BalanceSource source,
  ) {
    var at = _notLater(state, ofAccount, moment);
    if (source != BalanceSource.notification) return at;

    while (state.snapshots.any(
      (snapshot) =>
          snapshot.transactionId != null &&
          snapshot.moment.compareTo(SnapshotMoment(at, 1)) == 0,
    )) {
      at = at.add(const Duration(microseconds: 1));
    }

    return at;
  }

  /// [moment], or the current one if the clock of a phone is ahead. Then it is
  /// also after every balance of the account: the commands of a batch can come at
  /// the same moment, and an expense must not get into the balance that was
  /// entered before it.
  DateTime _notLater(UserState state, String ofAccount, DateTime moment) {
    var latest = _clock.now();
    if (!moment.isAfter(latest)) return moment;

    for (final BalanceSnapshot(:accountId, moment: SnapshotMoment(:at, :rank))
        in state.snapshots) {
      // The end of a statement day can still be ahead.
      if (accountId == ofAccount && rank == 1 && !at.isBefore(latest)) {
        latest = at.add(const Duration(microseconds: 1));
      }
    }

    return latest;
  }

  /// Null also when the calculated balance is beyond the range of [Money]: the
  /// new balance is what corrects it.
  Money? _compare(UserState state, BalanceSnapshot snapshot) {
    try {
      return DiscrepancyResolver.compare(state, snapshot);
    } on RangeError {
      return null;
    }
  }
}
