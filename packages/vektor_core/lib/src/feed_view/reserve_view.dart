import '../json_reader.dart';
import '../money/money.dart';

/// The contingency reserve and the "for people and the unexpected" line of the
/// open period (UC-5).
class ReserveView {
  const ReserveView({
    required this.accountId,
    required this.amount,
    this.line,
    required this.lineLeft,
    this.expenses = const [],
  });

  factory ReserveView.fromJson(
    Object? json, [
    JsonPlace at = const JsonPlace('reserve'),
  ]) => readObject(
    json,
    at,
    (fields) => ReserveView(
      accountId: fields.required('accountId', readUuid),
      amount: fields.required('amount', readTotal),
      line: fields.optional('line', readTotal),
      lineLeft: fields.required('lineLeft', readTotal),
      expenses:
          fields.optional('expenses', readList(CoveredExpense.fromJson)) ??
          const [],
    ),
  );

  final String accountId;

  /// What is in the reserve now, without what [expenses] took from it.
  final Money amount;

  /// Of this period. Null when it is not set and in the initial period, which
  /// has none.
  final Money? line;
  final Money lineLeft;

  /// Those "for people and the unexpected" of this period, by date.
  final List<CoveredExpense> expenses;

  Map<String, Object?> toJson() => {
    'accountId': accountId,
    'amount': amount.toJson(),
    'line': ?line?.toJson(),
    'lineLeft': lineLeft.toJson(),
    'expenses': [for (final expense in expenses) expense.toJson()],
  };
}

/// What an expense was covered from: first the line, then the reserve. The rest
/// of it reduces "can spend".
class CoveredExpense {
  const CoveredExpense({
    required this.transactionId,
    required this.byLine,
    required this.byReserve,
  });

  factory CoveredExpense.fromJson(
    Object? json, [
    JsonPlace at = const JsonPlace('expense'),
  ]) => readObject(
    json,
    at,
    (fields) => CoveredExpense(
      transactionId: fields.required('transactionId', readUuid),
      byLine: fields.required('byLine', readTotal),
      byReserve: fields.required('byReserve', readTotal),
    ),
  );

  final String transactionId;
  final Money byLine;
  final Money byReserve;

  Map<String, Object?> toJson() => {
    'transactionId': transactionId,
    'byLine': byLine.toJson(),
    'byReserve': byReserve.toJson(),
  };
}
