import 'package:vektor_core/vektor_core.dart';

import '../engine/state_loader.dart';
import '../engine/user_state.dart';
import '../store/account_store.dart';
import '../store/ledger_store.dart';
import '../store/scoped_db.dart';
import '../store/settings_store.dart';
import 'discrepancy_resolver.dart';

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
    this.intent,
  });

  final String accountId;
  final CurrencyRole currencyRole;
  final Money amount;
  final DateTime occurredAt;
  final BalanceSource source;

  /// What it was made from, for example a notification: that is recorded once.
  final String? sourceRef;

  /// What the user chose. Null when it was not entered by hand: then the
  /// threshold decides.
  final EntryIntent? intent;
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
  });

  final String accountId;
  final CurrencyRole currencyRole;
  final Money amount;
  final BalanceKind kind;
  final DateTime at;
  final BalanceSource source;
}

/// Everything that changes a balance comes through here, in the order of the
/// spec (UC-18.6).
class Ingestor {
  Ingestor(this._clock, this._random);

  final Clock _clock;
  final RandomSource _random;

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
    final isLarge = switch (incoming.intent) {
      EntryIntent.everyday => false,
      EntryIntent.review => true,
      null => await _isLarge(db, incoming.currencyRole, incoming.amount),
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
      kind: isLarge ? 'large' : 'everyday',
    );

    if (isLarge) {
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
    );

    final difference = _compare(state, snapshot);

    // A small one needs no transaction: everyday spending is computed from the
    // balances.
    if (difference == null ||
        difference.minor == 0 ||
        !await _isLarge(db, incoming.currencyRole, difference)) {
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

  /// While the currency has no threshold, nothing is large.
  Future<bool> _isLarge(ScopedDb db, CurrencyRole role, Money amount) async {
    final settings = await loadSettings(db);
    final threshold = switch (role) {
      CurrencyRole.primary => settings.thresholdPrimary,
      CurrencyRole.second => settings.thresholdSecond,
    };

    return threshold != null && amount.minor.abs() >= threshold;
  }
}
