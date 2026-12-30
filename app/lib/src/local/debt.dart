import 'package:vektor_core/vektor_core.dart';

/// Somebody outside the app (UC-20). A row of `counterparties` in the replica.
class Counterparty {
  const Counterparty({required this.id, required this.name, this.archivedAt});

  final String id;
  final String name;

  /// Null while the person is not in the archive.
  final DateTime? archivedAt;

  bool get isArchived => archivedAt != null;
}

/// Throws an [Exception] if the row cannot be read.
Counterparty readCounterparty(Map<String, Object?> json) => switch (json) {
  {
    'id': final String id,
    'name': final String name,
    'archived_at': final String? archivedAt,
  } =>
    Counterparty(
      id: id,
      name: name,
      archivedAt: archivedAt == null ? null : DateTime.parse(archivedAt),
    ),
  _ => throw const FormatException('Not a person'),
};

/// A row of `debt_records` in the replica.
class DebtRecord {
  const DebtRecord({
    required this.id,
    required this.counterpartyId,
    required this.kind,
    required this.minor,
    required this.date,
    required this.expectedDate,
    required this.transactionId,
  });

  final String id;
  final String counterpartyId;
  final DebtKind kind;

  /// Always positive, in the primary currency.
  final int minor;
  final LocalDate date;
  final LocalDate? expectedDate;

  /// Null: cash, or before the app.
  final String? transactionId;
}

/// Throws an [Exception] if the row cannot be read.
DebtRecord readDebtRecord(Map<String, Object?> json) => switch (json) {
  {
    'id': final String id,
    'counterparty_id': final String counterpartyId,
    'kind': final String kind,
    'amount': final int amount,
    'date': final String date,
    'expected_date': final String? expectedDate,
    'transaction_id': final String? transactionId,
  } =>
    DebtRecord(
      id: id,
      counterpartyId: counterpartyId,
      kind: DebtKind.values.firstWhere(
        (value) => value.name == kind,
        orElse: () => throw const FormatException('A kind of a newer version'),
      ),
      minor: amount,
      date: LocalDate.parse(date),
      expectedDate: expectedDate == null ? null : LocalDate.parse(expectedDate),
      transactionId: transactionId,
    ),
  _ => throw const FormatException('Not a debt record'),
};

/// The last one first, on one day as the server closes them.
List<DebtRecord> debtRecordsOf(List<DebtRecord> records) =>
    [...records]..sort((a, b) {
      final byDay = b.date.compareTo(a.date);
      if (byDay != 0) return byDay;

      final byKind = b.kind.index - a.kind.index;

      return byKind == 0 ? b.id.compareTo(a.id) : byKind;
    });
