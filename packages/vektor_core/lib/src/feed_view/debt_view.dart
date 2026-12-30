import '../json_reader.dart';
import '../money/money.dart';
import '../time/local_date.dart';

/// What is between the user and one person outside the app (UC-20). An archived
/// one is here too, but in no sum.
class DebtView {
  const DebtView({
    required this.counterpartyId,
    required this.balance,
    this.parts = const [],
  });

  factory DebtView.fromJson(
    Object? json, [
    JsonPlace at = const JsonPlace('debt'),
  ]) => readObject(
    json,
    at,
    (fields) => DebtView(
      counterpartyId: fields.required('counterpartyId', readUuid),
      balance: fields.required('balance', readTotal),
      parts: fields.required('parts', readList(DebtPart.fromJson)),
    ),
  );

  final String counterpartyId;

  /// The sum of [parts]: above zero the person owes the user, below zero the
  /// user owes the person.
  final Money balance;

  /// What is still open, in the order in which repayments close it: the nearest
  /// expected date first, those without one last. Empty when all is settled.
  final List<DebtPart> parts;

  Map<String, Object?> toJson() => {
    'counterpartyId': counterpartyId,
    'balance': balance.toJson(),
    'parts': [for (final part in parts) part.toJson()],
  };
}

/// The rest of one debt record.
class DebtPart {
  const DebtPart({
    required this.recordId,
    required this.amount,
    this.expectedDate,
  });

  factory DebtPart.fromJson(
    Object? json, [
    JsonPlace at = const JsonPlace('part'),
  ]) => readObject(
    json,
    at,
    (fields) => DebtPart(
      recordId: fields.required('recordId', readUuid),
      amount: fields.required('amount', readTotal),
      expectedDate: fields.optional('expectedDate', readDate),
    ),
  );

  final String recordId;

  /// With the sign of the balance.
  final Money amount;
  final LocalDate? expectedDate;

  Map<String, Object?> toJson() => {
    'recordId': recordId,
    'amount': amount.toJson(),
    'expectedDate': ?expectedDate?.toString(),
  };
}
