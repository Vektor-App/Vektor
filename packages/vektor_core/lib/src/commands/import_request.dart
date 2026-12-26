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

  ImportLine withoutId() => ImportLine(
    lineNo: lineNo,
    amount: amount,
    occurredOn: occurredOn,
    occurredAt: occurredAt,
    merchant: merchant,
    statementLine: statementLine,
  );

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

/// What the client sends of a statement (UC-16), to see what an import would do
/// and to import it.
class ImportRequest {
  const ImportRequest({
    required this.accountId,
    required this.fileName,
    required this.fileHash,
    required this.period,
    required this.lines,
    this.balance,
    required this.templateId,
    this.signatureInvalidAccepted = false,
  });

  final String accountId;
  final String fileName;

  /// SHA-256 of the file, in hex.
  final String fileHash;
  final ImportPeriod period;

  /// Every line has its own number.
  final List<ImportLine> lines;
  final StatementBalance? balance;
  final String templateId;

  /// The signature of the file is not valid, and the user imports it anyway.
  final bool signatureInvalidAccepted;

  Map<String, Object?> toJson() => {
    'accountId': accountId,
    'fileName': fileName,
    'fileHash': fileHash,
    'period': {'from': '${period.from}', 'to': '${period.to}'},
    'lines': [for (final line in lines) line.toJson()],
    'balance': ?switch (balance) {
      null => null,
      (:final amount, :final date) => {
        'amount': amount.toJson(),
        'date': '$date',
      },
    },
    'templateId': templateId,
    'signatureInvalidAccepted': signatureInvalidAccepted,
  };
}
