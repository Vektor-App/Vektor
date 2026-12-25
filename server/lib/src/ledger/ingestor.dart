import 'package:vektor_core/vektor_core.dart';

import '../engine/savings_ledger.dart';
import '../engine/state_loader.dart';
import '../engine/user_state.dart';
import '../store/account_store.dart';
import '../store/ledger_store.dart';
import '../store/savings_store.dart';
import '../store/scoped_db.dart';
import 'assignment_service.dart';
import 'discrepancy_resolver.dart';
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
    this.intent,
    this.hasPurpose = false,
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

  /// What the user chose. Null when it was not entered by hand: then the
  /// threshold decides.
  final EntryIntent? intent;

  /// The user also said what it was for: that is set after it is recorded.
  final bool hasPurpose;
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
    final occurredAt = _notLater(
      state,
      incoming.accountId,
      incoming.occurredAt,
    );
    final transaction = Transaction(
      id: _random.uuid(),
      accountId: incoming.accountId,
      amount: incoming.amount,
      source: incoming.source,
      occurredAt: occurredAt,
      occurredOn: state.timeZone.dateOf(occurredAt),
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
      merchant: incoming.merchant,
      isHold: incoming.isHold,
      kind: isForReview ? 'large' : 'everyday',
    );

    if (!incoming.hasPurpose &&
        (isOfOutside ||
            !await _joinTransfer(
              db,
              state,
              transaction,
              incoming.currencyRole,
              isEveryday: incoming.intent == EntryIntent.everyday,
            )) &&
        isForReview) {
      await insertReviewItem(
        db,
        id: _random.uuid(),
        kind: ReviewItemKind.large.name,
        transactionId: transaction.id,
      );
    }

    if (DiscrepancyResolver.lateArrival(state, transaction)
        case final unknown?) {
      final left = unknown.amount - transaction.amount;
      final isExplained = left.isNegative != unknown.amount.isNegative;
      await setRemaining(db, unknown.id, isExplained ? 0 : left.minor);
    }

    return transaction.id;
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
      if (pair != null && await _isCalledEveryday(db, pair)) pair = null;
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

  /// Entered by hand as such, or called so in the review.
  Future<bool> _isCalledEveryday(ScopedDb db, Transaction t) async {
    if (!t.amount.isNegative) return false;

    final stored = (await findTransaction(db, t.id))!;

    return t.assignment is Everyday ||
        t.assignment == null && stored.isManual && stored.kind == 'everyday';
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
    final at = _notLater(state, incoming.accountId, incoming.at);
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
    );

    final difference = _compare(state, snapshot);

    // A small one needs no transaction: everyday spending is computed from the
    // balances.
    if (difference == null ||
        difference.minor == 0 ||
        !await isLarge(db, incoming.currencyRole, difference.minor)) {
      return;
    }

    final id = _random.uuid();
    await insertTransaction(
      db,
      id: id,
      accountId: snapshot.accountId,
      amount: difference.minor,
      occurredAt: at,
      occurredOn: '${state.timeZone.dateOf(at)}',
      source: incoming.source.name,
      kind: 'discrepancy',
      discrepancyOf: snapshot.id,
    );
    await insertReviewItem(
      db,
      id: _random.uuid(),
      kind: ReviewItemKind.discrepancy.name,
      transactionId: id,
    );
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
