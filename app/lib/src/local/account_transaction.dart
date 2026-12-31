import 'package:vektor_core/vektor_core.dart';

enum TransactionKind { everyday, large, discrepancy }

/// How much of a transaction can be corrected.
enum Correctable { nothing, amount, everything }

/// A row of `transactions` in the replica.
class AccountTransaction {
  const AccountTransaction({
    required this.id,
    required this.accountId,
    required this.minor,
    required this.occurredOn,
    required this.occurredAt,
    required this.source,
    required this.kind,
    required this.assignment,
    required this.merchant,
    required this.isHold,
    required this.transferId,
    required this.isMerged,
    this.isRecordAuthor,
    this._otherSources = const {},
  });

  final String id;
  final String accountId;

  /// Negative for an expense, in the currency of the account. Of a discrepancy
  /// only what is still not accounted for.
  final int minor;

  /// On the calendar of the user.
  final LocalDate occurredOn;

  /// Null for a line of a statement: that has only a day.
  final DateTime? occurredAt;
  final BalanceSource source;
  final TransactionKind kind;

  /// Null while there is none, or when it is that of a transfer.
  final Assignment? assignment;
  final String? merchant;
  final bool isHold;

  /// Of the transfer between two accounts that it is a side of.
  final String? transferId;

  /// Others are merged into it.
  final bool isMerged;

  /// Its record in a shared ledger was made of it, so it follows it. False: it
  /// was linked to that later. Null: it has none, or the server does not say it.
  final bool? isRecordAuthor;
  final Set<BalanceSource> _otherSources;

  /// Also of those that are merged into it.
  Set<BalanceSource> get sources => {source, ..._otherSources};

  /// The user has not said yet what it was.
  bool get isWaiting =>
      kind != TransactionKind.everyday && assignment == null && !isTransfer;

  bool get isTransfer => transferId != null;

  /// The rule of `MarkPayment`: an expense that has no other meaning yet.
  bool get canPay =>
      minor < 0 &&
      !isTransfer &&
      switch (assignment) {
        null || Everyday() => true,
        _ => false,
      };

  /// The rule of `DeleteTransaction`. [purpose] is that of its transfer. A
  /// payout keeps its inflow.
  bool canBeDeleted(Assignment? purpose) => (purpose ?? assignment) is! Payout;

  /// What `EditTransaction` can change. The [otherSide] is that of a transfer or
  /// an exchange.
  Correctable correctable(AccountTransaction? otherSide, Assignment? purpose) {
    final sides = [this, ?otherSide];
    final assignment = purpose ?? this.assignment;
    final isPayout = assignment is Payout;

    // The bank says what a hold is.
    if (sides.any((one) => one.isHold)) return Correctable.nothing;

    final unknown = sides.where(
      (one) => one.kind == TransactionKind.discrepancy,
    );
    if (unknown.isEmpty) {
      return isPayout ? Correctable.amount : Correctable.everything;
    }

    // It is what its balance says, only a purpose can be of a part of it.
    final isPlain =
        !isTransfer &&
        switch (assignment) {
          null || Everyday() || LargeOther() || OtherIncome() => true,
          _ => false,
        };

    return isPlain || unknown.any((one) => one.isMerged)
        ? Correctable.nothing
        : Correctable.amount;
  }

  /// Of a transfer or of an exchange. Null also when it is neither.
  AccountTransaction? otherSideIn(List<AccountTransaction> all) {
    final assignment = this.assignment;
    bool isOther(AccountTransaction other) =>
        switch ((assignment, other.assignment)) {
          _ when isTransfer => other.transferId == transferId,
          (Exchange(:final exchangeId), Exchange(exchangeId: final of)) =>
            of == exchangeId,
          _ => false,
        };

    return all.where((other) => other.id != id && isOther(other)).firstOrNull;
  }
}

/// A row that is in no list, but says something about another one.
typedef TransactionRow = ({
  AccountTransaction transaction,
  String? mergedInto,
  bool isGone,
});

/// Throws an [Exception] if the row cannot be read.
TransactionRow readTransaction(Map<String, Object?> json) => switch (json) {
  {
    'id': final String id,
    'account_id': final String accountId,
    'amount': final int amount,
    'occurred_on': final String occurredOn,
    'occurred_at': final String? occurredAt,
    'source': final String source,
    'kind': final String kind,
    'status': final String status,
    'assignment': final assignment,
    'transfer_id': final String? transferId,
    'merged_into': final String? mergedInto,
    'remaining': final int? remaining,
    'merchant': final String? merchant,
    'deleted_at': final String? deletedAt,
  } =>
    (
      transaction: AccountTransaction(
        id: id,
        accountId: accountId,
        minor: remaining ?? amount,
        occurredOn: LocalDate.parse(occurredOn),
        occurredAt: occurredAt == null ? null : DateTime.parse(occurredAt),
        source: _byName(BalanceSource.values, source),
        kind: _byName(TransactionKind.values, kind),
        assignment: assignment == null ? null : Assignment.fromJson(assignment),
        merchant: merchant,
        isHold: status == 'hold',
        transferId: transferId,
        isMerged: false,
        // Not in a row of a server that is older than this app.
        isRecordAuthor: json['is_record_author'] as bool?,
      ),
      mergedInto: mergedInto,
      // Later transactions have explained all of a discrepancy.
      isGone: deletedAt != null || status == 'cancelled' || remaining == 0,
    ),
  _ => throw const FormatException('Not a transaction'),
};

/// Those that count, the last one first.
List<AccountTransaction> transactionsOf(List<TransactionRow> rows) {
  final merged = <String, List<AccountTransaction>>{};
  for (final (:transaction, :mergedInto, :isGone) in rows) {
    if (mergedInto != null && !isGone) {
      (merged[mergedInto] ??= []).add(transaction);
    }
  }

  return [
    for (final (:transaction, :mergedInto, :isGone) in rows)
      if (!isGone && mergedInto == null)
        if (merged[transaction.id] case final others?)
          _merged(transaction, others)
        else
          transaction,
  ]..sort(_lastFirst);
}

/// What was corrected in a transaction: "was → became".
sealed class TransactionChange {
  const TransactionChange(this.transactionId, this.at);

  final String transactionId;
  final DateTime at;
}

class AmountChange extends TransactionChange {
  const AmountChange(super.transactionId, super.at, this.was, this.became);

  final Money was;
  final Money became;
}

class MomentChange extends TransactionChange {
  const MomentChange(super.transactionId, super.at, this.was, this.became);

  final DateTime was;
  final DateTime became;
}

/// Of a line of a statement, which has only a day.
class DayChange extends TransactionChange {
  const DayChange(super.transactionId, super.at, this.was, this.became);

  final LocalDate was;
  final LocalDate became;
}

/// The ids of the accounts.
class AccountChange extends TransactionChange {
  const AccountChange(super.transactionId, super.at, this.was, this.became);

  final String was;
  final String became;
}

/// Null: it was not said.
class AssignmentChange extends TransactionChange {
  const AssignmentChange(super.transactionId, super.at, this.was, this.became);

  final Assignment? was;
  final Assignment? became;
}

/// A row of `transaction_history`. Throws an [Exception] if it cannot be read,
/// also for a field that this version does not show.
TransactionChange readTransactionChange(Map<String, Object?> json) =>
    switch (json) {
      {
        'transaction_id': final String id,
        'at': final String at,
        'field': 'amount',
        'was': final Map<String, Object?> was,
        'became': final Map<String, Object?> became,
      } =>
        AmountChange(id, DateTime.parse(at), _money(was), _money(became)),
      {
        'transaction_id': final String id,
        'at': final String at,
        'field': 'occurredAt',
        'was': final String was,
        'became': final String became,
      } =>
        MomentChange(
          id,
          DateTime.parse(at),
          DateTime.parse(was),
          DateTime.parse(became),
        ),
      {
        'transaction_id': final String id,
        'at': final String at,
        'field': 'occurredOn',
        'was': final String was,
        'became': final String became,
      } =>
        DayChange(
          id,
          DateTime.parse(at),
          LocalDate.parse(was),
          LocalDate.parse(became),
        ),
      {
        'transaction_id': final String id,
        'at': final String at,
        'field': 'accountId',
        'was': final String was,
        'became': final String became,
      } =>
        AccountChange(id, DateTime.parse(at), was, became),
      {
        'transaction_id': final String id,
        'at': final String at,
        'field': 'assignment',
        'was': final was,
        'became': final became,
      } =>
        AssignmentChange(
          id,
          DateTime.parse(at),
          was == null ? null : Assignment.fromJson(was),
          became == null ? null : Assignment.fromJson(became),
        ),
      _ => throw const FormatException('Not a change of a transaction'),
    };

/// Those of the transaction [id], the last one first.
List<TransactionChange> changesOf(List<TransactionChange> changes, String id) =>
    [
      for (final change in changes)
        if (change.transactionId == id) change,
    ]..sort((a, b) {
      final byMoment = b.at.compareTo(a.at);

      return byMoment == 0 ? _order(a) - _order(b) : byMoment;
    });

/// Of the fields that one command has changed.
int _order(TransactionChange change) => switch (change) {
  AmountChange() => 0,
  AccountChange() => 1,
  MomentChange() || DayChange() => 2,
  AssignmentChange() => 3,
};

int _lastFirst(AccountTransaction a, AccountTransaction b) {
  final byDay = b.occurredOn.compareTo(a.occurredOn);
  if (byDay != 0) return byDay;

  final (atA, atB) = (a.occurredAt, b.occurredAt);
  final byMoment = atA == null || atB == null
      ? (atA == null ? 1 : 0) - (atB == null ? 1 : 0)
      : atB.compareTo(atA);

  return byMoment == 0 ? b.id.compareTo(a.id) : byMoment;
}

/// The bank knows the name that was not entered.
AccountTransaction _merged(
  AccountTransaction transaction,
  List<AccountTransaction> others,
) => AccountTransaction(
  id: transaction.id,
  accountId: transaction.accountId,
  minor: transaction.minor,
  occurredOn: transaction.occurredOn,
  occurredAt: transaction.occurredAt,
  source: transaction.source,
  kind: transaction.kind,
  assignment: transaction.assignment,
  merchant:
      transaction.merchant ??
      others.map((other) => other.merchant).nonNulls.firstOrNull,
  isHold: transaction.isHold,
  transferId: transaction.transferId,
  isMerged: true,
  isRecordAuthor: transaction.isRecordAuthor,
  otherSources: {for (final other in others) other.source},
);

Money _money(Map<String, Object?> json) => switch (json) {
  {'minor': final int minor, 'currency': final String code}
      when currencies.containsKey(code) =>
    Money(minor, currencies[code]!),
  _ => throw const FormatException('Not an amount'),
};

T _byName<T extends Enum>(List<T> values, String name) => values.firstWhere(
  (value) => value.name == name,
  orElse: () => throw const FormatException('A value of a newer version'),
);
