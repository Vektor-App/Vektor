import 'dart:typed_data';

import 'package:vektor_core/vektor_core.dart';

import '../import/container_unpacker.dart';
import '../import/pdf_reader.dart';
import '../import/unpack_task.dart';
import 'amount_text.dart';
import 'parse_runner.dart';
import 'statement_text.dart';
import 'table_rows.dart';
import 'template_matcher.dart';

/// Why a line is not a transaction.
enum UnparsedReason {
  noAmount,

  /// The server records none.
  zeroAmount,
  otherCurrency,
  noDate,

  /// One that is only planned.
  futureDate,
}

/// A line that stays on the device.
typedef UnparsedLine = ({int lineNo, String text, UnparsedReason reason});

class ParsedStatement {
  const ParsedStatement({
    required this.lines,
    required this.unparsed,
    required this.period,
    required this.balance,
  });

  final List<ImportLine> lines;
  final List<UnparsedLine> unparsed;

  /// From the first to the last date in the lines. Null: there is none.
  final ImportPeriod? period;

  /// Null also when it is not clear.
  final StatementBalance? balance;
}

/// Reads the transactions of a statement with a template, on the device.
class StatementParser {
  const StatementParser(this._runner, {this._timeout = parseTimeout});

  final ParseRunner _runner;
  final Duration _timeout;

  static const parseTimeout = Duration(seconds: 30);

  /// [currency] is that of the account, [today] the day of the user. Throws
  /// [Unreadable].
  Future<ParsedStatement> parse(
    StatementTemplate template,
    Unpacked unpacked, {
    required Currency currency,
    required LocalDate today,
  }) async {
    try {
      return await _runner.run(
        StatementTask(template, unpacked.files, currency, today),
        _timeout,
      );
    } on ParseTimeout {
      throw const Unreadable(UnreadableReason.timeout);
    } on ParseFailed {
      throw const Unreadable(UnreadableReason.failed);
    }
  }
}

class StatementTask extends ParseTask<ParsedStatement> {
  const StatementTask(this._template, this._files, this._currency, this._today);

  static const type = 'statement';

  final StatementTemplate _template;
  final List<UnpackedFile> _files;
  final Currency _currency;
  final LocalDate _today;

  List<UnpackedFile> get _ofType => [
    for (final file in _files)
      if (isOfType(_template, file)) file,
  ];

  @override
  Map<String, Object?> toJson() => {
    'type': type,
    'template': _template.toJson(),
    'unpacked': UnpackTask.writeFiles(_ofType),
    'currency': _currency.code,
    'today': '$_today',
  };

  @override
  List<Uint8List> get files => UnpackTask.bytesOf(_ofType);

  @override
  ParsedStatement readResult(Object? json, List<Uint8List> files) {
    final result = json! as Map<String, Object?>;
    if (result['error'] case final String error) {
      throw Unreadable(UnreadableReason.values.byName(error));
    }

    Money money(Object? minor) => Money(minor! as int, _currency);
    LocalDate date(Object? text) => LocalDate.parse(text! as String);

    return ParsedStatement(
      lines: [
        for (final line in result['lines']! as List<Object?>)
          if (line case [
            final int lineNo,
            final int minor,
            final String day,
            final String? merchant,
            final String? externalId,
            final String statementLine,
          ])
            ImportLine(
              lineNo: lineNo,
              amount: money(minor),
              occurredOn: date(day),
              merchant: merchant,
              externalId: externalId,
              statementLine: statementLine,
            ),
      ],
      unparsed: [
        for (final line in result['unparsed']! as List<Object?>)
          if (line case [
            final int lineNo,
            final String text,
            final String reason,
          ])
            (
              lineNo: lineNo,
              text: text,
              reason: UnparsedReason.values.byName(reason),
            ),
      ],
      period: switch (result['period']) {
        [final from, final to] => (from: date(from), to: date(to)),
        _ => null,
      },
      balance: switch (result['balance']) {
        [final minor, final day] => (amount: money(minor), date: date(day)),
        _ => null,
      },
    );
  }

  /// The result in JSON.
  static Object perform(Map<String, Object?> json, List<Uint8List> bytes) {
    try {
      final ParsedStatement(:lines, :unparsed, :period, :balance) = _Reading(
        Template.fromJson(json['template']) as StatementTemplate,
        currencies[json['currency']]!,
        LocalDate.parse(json['today']! as String),
      ).read(UnpackTask.readFiles(json['unpacked'], bytes));

      return {
        'lines': [
          for (final line in lines)
            [
              line.lineNo,
              line.amount.minor,
              '${line.occurredOn}',
              line.merchant,
              line.externalId,
              line.statementLine,
            ],
        ],
        'unparsed': [
          for (final (:lineNo, :text, :reason) in unparsed)
            [lineNo, text, reason.name],
        ],
        'period': period == null ? null : ['${period.from}', '${period.to}'],
        'balance': balance == null
            ? null
            : [balance.amount.minor, '${balance.date}'],
      };
    } on Unreadable catch (e) {
      return {'error': e.reason.name};
    }
  }
}

/// What the template finds in a row.
class _Record {
  _Record(this.row, this.date, this.amount, this.reason, this.description);

  final StatementRow row;
  final LocalDate? date;

  /// Below zero for an expense.
  final Money? amount;

  /// Why there is no [amount].
  final UnparsedReason? reason;

  /// Goes on in the next rows of a page.
  final List<String> description;
}

class _Reading {
  _Reading(this._template, this._currency, this._today);

  final StatementTemplate _template;
  final Currency _currency;
  final LocalDate _today;

  late final _dates = StatementDates(_template.dateFormat, _today);
  late final _balanceAfter = switch (_template.balanceAfter) {
    null => null,
    final text => phrase(text),
  };

  /// The texts of the rows with the balance.
  final _balanceTexts = <String>[];

  ParsedStatement read(List<UnpackedFile> files) {
    final file =
        files.where((file) => hasHeader(_template, file)).firstOrNull ??
        files.firstOrNull;

    final records = switch (file) {
      null => throw const Unreadable(UnreadableReason.wrongTemplate),
      PlainFile(:final bytes) => _ofTable(bytes),
      PdfFile(:final pages) => _ofPages(pages),
    };
    final lines = <ImportLine>[];
    final unparsed = <UnparsedLine>[];
    final ids = <String, int>{};

    String? idOf(_Record record) {
      final id = _cell(record.row, _template.bankId);

      return id.isEmpty || id.length > maxNameLength ? null : id;
    }

    for (final record in records) {
      if (idOf(record) case final id?) ids[id] = (ids[id] ?? 0) + 1;
    }

    for (final record in records) {
      final _Record(:row, :date, :amount) = record;
      final reason =
          record.reason ??
          (date == null
              ? UnparsedReason.noDate
              : date.compareTo(_today) > 0
              ? UnparsedReason.futureDate
              : null);

      if (reason != null) {
        unparsed.add((
          lineNo: row.lineNo,
          text: cutText(oneLine(row.text), maxStatementLineLength),
          reason: reason,
        ));
        continue;
      }

      final description = record.description
          .where((part) => part.isNotEmpty)
          .join(' ');
      final id = idOf(record);

      lines.add(
        ImportLine(
          lineNo: row.lineNo,
          amount: amount!,
          occurredOn: date!,
          merchant: description.isEmpty
              ? null
              : cutText(description, maxNameLength),
          // One that is there twice is not of a transaction.
          externalId: id == null || ids[id]! > 1 ? null : id,
          statementLine: description.isEmpty
              ? _amountText(row)
              : cutText(description, maxStatementLineLength),
        ),
      );
    }

    final days = [
      for (final _Record(:date) in records)
        if (date != null && date.compareTo(_today) <= 0) date,
    ]..sort();
    final period = days.isEmpty ? null : (from: days.first, to: days.last);

    return ParsedStatement(
      lines: lines,
      unparsed: unparsed,
      period: period,
      balance: _balanceAfter == null
          ? _balanceInColumn(records, period?.to)
          : _balanceInText(period?.to),
    );
  }

  List<_Record> _ofTable(Uint8List bytes) {
    final text = decodeTable(bytes, _template.encoding!);
    if (text == null) throw const Unreadable(UnreadableReason.wrongTemplate);

    final separator = _template.separator!.character;
    final isHeader = headerTest(_template.header ?? '', separator);
    final rows = <StatementRow>[];
    var isBelow = false;

    for (final row in tableRows(text, separator)) {
      if (!isBelow && rows.length < maxRowsToHeader && isHeader(row)) {
        for (final above in rows) {
          _takeBalance(_textOf(above));
        }
        rows.clear();
        isBelow = true;
        continue;
      }

      rows.add(row);
      _checkCount(rows.length);
    }

    return [
      for (final row in rows)
        if (_recordOf(row) case final record
            when _isComplete(record) || !_takeBalance(_textOf(row)))
          record,
    ];
  }

  /// What is neither a transaction nor a part of one is not a line: a page has
  /// much more text than its table.
  List<_Record> _ofPages(List<PdfPage> pages) {
    final records = <_Record>[];
    PageRow? last;

    for (final place in pageRows(pages, _template.columnStarts!)) {
      final record = _recordOf(place.row);
      // Also one that cannot be read: it must not get lost.
      final hasAmount = _amountText(place.row).contains(_digit);

      if (!_isComplete(record) && _takeBalance(place.row.text)) {
        last = null;
      } else if (record.date != null || hasAmount) {
        records.add(record);
        _checkCount(records.length);
        last = place;
      } else if (last != null && _goesOn(last, place)) {
        records.last.description.addAll(record.description);
        last = place;
      } else {
        last = null;
      }
    }

    return records;
  }

  /// [next] is right under [row] and has only a description.
  bool _goesOn(PageRow row, PageRow next) =>
      row.page == next.page &&
      next.top - row.bottom < next.bottom - next.top &&
      _cell(next.row, _template.date).isEmpty &&
      _amountText(next.row).isEmpty;

  static void _checkCount(int count) {
    if (count > maxImportLines) {
      throw const Unreadable(UnreadableReason.tooLarge);
    }
  }

  static bool _isComplete(_Record record) =>
      record.date != null && record.reason == null;

  _Record _recordOf(StatementRow row) {
    final (amount, reason) = _amountOf(row);

    return _Record(
      row,
      _dates.read(_cell(row, _template.date)),
      amount,
      reason,
      [for (final column in _template.description) _cell(row, column)],
    );
  }

  /// Empty when the row is shorter, and for no column.
  static String _cell(StatementRow row, int? column) =>
      column == null || column > row.cells.length
      ? ''
      : oneLine(row.cells[column - 1]);

  String _amountText(StatementRow row) =>
      [_template.amount, _template.expense, _template.income]
          .map((column) => _cell(row, column))
          .where((text) => text.isNotEmpty)
          .join(' ');

  /// The amount, or why there is none.
  (Money?, UnparsedReason?) _amountOf(StatementRow row) {
    var isOther = false;
    var isWrong = false;

    /// Null for an empty cell, also with a dash in it.
    Money? read(int? column) {
      final text = _cell(row, column);
      if (!text.contains(_digit)) return null;

      final found = statementAmount(text, _currency, _template.decimal);
      isOther |= found.isOther;
      isWrong |= found.money == null;

      return found.money;
    }

    final zero = Money(0, _currency);
    final Money? amount;

    if (_template.amount case final column?) {
      final found = read(column);
      amount = found != null && _template.sign == AmountSign.plusIsExpense
          ? zero - found
          : found;
    } else {
      final expense = read(_template.expense);
      final income = read(_template.income);
      // Some banks write 0.00 in the other column.
      final hasExpense = expense != null && expense.minor != 0;
      final hasIncome = income != null && income.minor != 0;
      isWrong |= hasExpense && hasIncome || hasIncome && income.isNegative;

      // With a minus or without, it is an expense.
      amount = !hasExpense
          ? income ?? expense
          : expense.isNegative
          ? expense
          : zero - expense;
    }

    final currency = _cell(row, _template.currency);
    if (_template.currency != null &&
        !currenciesOf(currency).contains(_currency.code)) {
      isOther = true;
    }

    if (amount == null && !isOther || isWrong && !isOther) {
      return (null, UnparsedReason.noAmount);
    }
    if (isOther) return (null, UnparsedReason.otherCurrency);

    return amount!.minor == 0
        ? (null, UnparsedReason.zeroAmount)
        : (amount, null);
  }

  /// The balance of the newest line, if that is of the last day of the file.
  StatementBalance? _balanceInColumn(List<_Record> records, LocalDate? last) {
    if (_template.balance == null) return null;

    final newest =
        (_template.balanceLine == BalanceLine.last ? records.reversed : records)
            // Such as a total under the table.
            .where(
              (record) =>
                  record.date != null ||
                  _cell(record.row, _template.balance).isNotEmpty,
            )
            .firstOrNull;
    if (newest == null || newest.date == null || newest.date != last) {
      return null;
    }

    final amount = statementAmount(
      _cell(newest.row, _template.balance),
      _currency,
      _template.decimal,
    ).money;

    return amount == null ? null : (amount: amount, date: last!);
  }

  static String _textOf(StatementRow row) => row.cells.join(' ');

  /// Keeps the text of a [row] if it is the one with the balance.
  bool _takeBalance(String row) {
    final text = oneLine(row);
    final match = _balanceAfter?.firstMatch(text);
    if (match == null) return false;

    _balanceTexts.add(text.substring(match.end));

    return true;
  }

  /// At the end of the day that the text names, else of the [last] one. Null when
  /// the statement has several.
  StatementBalance? _balanceInText(LocalDate? last) {
    final found = <StatementBalance>{};

    for (final text in _balanceTexts) {
      final (day, rest) = _dates.take(text);
      final from = rest.indexOf(
        RegExp(r'[+\-−–]? ?(?:\p{Sc} ?)?\d', unicode: true),
      );
      if (from < 0) continue;

      final amount = statementAmount(
        rest.substring(from),
        _currency,
        _template.decimal,
      ).money;
      final date = day ?? last;
      if (amount == null || date == null || date.compareTo(_today) > 0) {
        return null;
      }

      found.add((amount: amount, date: date));
    }

    return found.length == 1 ? found.single : null;
  }
}

final _digit = RegExp(r'\d');
