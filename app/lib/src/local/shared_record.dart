import 'package:vektor_core/vektor_core.dart';

/// A shared expense or a settlement in the ledger of a pair (UC-23), as this
/// user sees it. A row of `shared_expenses` or `settlements` in the replica.
class SharedRecord {
  const SharedRecord({
    required this.id,
    required this.pairId,
    required this.minor,
    required this.date,
    required this.payer,
    required this.shares,
    required this.whatFor,
    required this.isDeleted,
    required this.isOtherCurrency,
  });

  final String id;
  final String pairId;

  /// Always positive, in the currency of the pair.
  final int minor;
  final LocalDate date;

  /// Who has paid, or has given the money.
  final Payer payer;

  /// Null for a settlement.
  final ShareSpec? shares;
  final String? whatFor;

  /// It stays in the ledger, and is not counted.
  final bool isDeleted;

  /// The own money went from an account in another currency, or came to one. Only
  /// this user knows it.
  final bool isOtherCurrency;

  bool get isSettlement => shares == null;

  /// What a transaction of it is for.
  Assignment get purpose => isSettlement ? Settlement(id) : Shared(id);
}

/// Throws an [Exception] if the row cannot be read.
SharedRecord readSharedExpense(Map<String, Object?> json) => switch (json) {
  {'shares': final Object shares, 'what_for': final String? whatFor} =>
    _readRecord(json, ShareSpec.fromJson(shares), whatFor),
  _ => throw const FormatException('Not a shared expense'),
};

/// Throws an [Exception] if the row cannot be read.
SharedRecord readSettlement(Map<String, Object?> json) =>
    _readRecord(json, null, null);

SharedRecord _readRecord(
  Map<String, Object?> json,
  ShareSpec? shares,
  String? whatFor,
) => switch (json) {
  {
    'id': final String id,
    'pair_id': final String pairId,
    'amount': final int amount,
    'date': final String date,
    'payer': final String payer,
    'deleted': final bool isDeleted,
  } =>
    SharedRecord(
      id: id,
      pairId: pairId,
      minor: amount,
      date: LocalDate.parse(date),
      payer: _payerOf(payer),
      shares: shares,
      whatFor: whatFor,
      isDeleted: isDeleted,
      // Not in a row of an older server.
      isOtherCurrency: json['is_other_currency'] == true,
    ),
  _ => throw const FormatException('Not a record of a ledger'),
};

/// What one change of a record has touched. The others are null.
typedef SharedFields = ({
  Money? amount,
  LocalDate? date,
  Payer? payer,
  ShareSpec? shares,

  /// Null in it: nothing was said.
  ({String? text})? whatFor,
  bool? isDeleted,
});

/// A row of `shared_history` in the replica.
class SharedChange {
  const SharedChange({
    required this.id,
    required this.recordId,
    required this.isOwn,
    required this.at,
    required this.was,
    required this.became,
  });

  final String id;
  final String recordId;

  /// Made by this user, not by the other one.
  final bool isOwn;
  final DateTime at;

  /// Null: the record was made.
  final SharedFields? was;
  final SharedFields became;
}

/// Throws an [Exception] if the row cannot be read.
SharedChange readSharedChange(Map<String, Object?> json) => switch (json) {
  {
    'id': final String id,
    'record_id': final String recordId,
    'is_own': final bool isOwn,
    'at': final String at,
    'was': final Map<String, Object?>? was,
    'became': final Map<String, Object?> became,
  } =>
    SharedChange(
      id: id,
      recordId: recordId,
      isOwn: isOwn,
      at: DateTime.parse(at),
      was: was == null ? null : _readFields(was),
      became: _readFields(became),
    ),
  _ => throw const FormatException('Not a change of a record'),
};

SharedFields _readFields(Map<String, Object?> json) => (
  amount: switch (json['amount']) {
    null => null,
    final amount => readMoney(amount, const JsonPlace('amount')),
  },
  date: switch (json['date']) {
    null => null,
    final date => LocalDate.parse('$date'),
  },
  payer: switch (json['payer']) {
    null => null,
    final payer => _payerOf('$payer'),
  },
  shares: switch (json['shares']) {
    null => null,
    final shares => ShareSpec.fromJson(shares),
  },
  whatFor: json.containsKey('whatFor')
      ? (text: json['whatFor'] as String?)
      : null,
  isDeleted: json['deleted'] as bool?,
);

Payer _payerOf(String name) => Payer.values.firstWhere(
  (value) => value.name == name,
  orElse: () => throw const FormatException('A payer of a newer version'),
);

/// The last one first: by the day, on one day by when they were made, which the
/// [changes] know.
List<SharedRecord> sharedRecordsOf(
  List<SharedRecord> records,
  List<SharedChange> changes,
) {
  final madeAt = {
    for (final change in changes)
      if (change.was == null) change.recordId: change.at,
  };
  final unknown = DateTime.utc(0);

  return [...records]..sort((a, b) {
    final byDay = b.date.compareTo(a.date);
    if (byDay != 0) return byDay;

    final byMoment = (madeAt[b.id] ?? unknown).compareTo(
      madeAt[a.id] ?? unknown,
    );

    return byMoment == 0 ? b.id.compareTo(a.id) : byMoment;
  });
}
