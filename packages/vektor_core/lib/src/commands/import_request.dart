import '../money/money.dart';
import '../time/local_date.dart';

/// A line of a statement that a template has read. It is all of the file that
/// leaves the device, with the balance.
class ImportLine {
  const ImportLine({
    required this.lineNo,
    required this.amount,
    required this.occurredOn,
    this.occurredAt,
    this.merchant,
    this.externalId,
    required this.statementLine,
  });

  /// Its place in the file, for the user and for the order of equal lines.
  final int lineNo;

  /// Below zero for an expense.
  final Money amount;
  final LocalDate occurredOn;

  /// Null when the bank gives only a day.
  final DateTime? occurredAt;
  final String? merchant;

  /// The id that the bank has given the transaction.
  final String? externalId;
  final String statementLine;

  Map<String, Object?> toJson() => {
    'lineNo': lineNo,
    'amount': amount.toJson(),
    'occurredOn': '$occurredOn',
    'occurredAt': ?occurredAt?.toUtc().toIso8601String(),
    'merchant': ?merchant,
    'externalId': ?externalId,
    'statementLine': statementLine,
  };
}

/// The days that a statement is for, both included.
typedef ImportPeriod = ({LocalDate from, LocalDate to});

/// The posted balance at the end of a day.
typedef StatementBalance = ({Money amount, LocalDate date});
