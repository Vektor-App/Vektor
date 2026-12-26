import 'dart:math';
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

  /// More cells than the header has: which one is the amount is not clear.
  extraCells,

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

  /// The cells of a table that has a header.
  late int? _width = _template.fileType == StatementFileType.csv
      ? headerWidth(_template)
      : null;

  /// The texts after [_balanceAfter], each with its row. `isInAmount`: the
  /// number is in the column of the amounts.
  final _balanceTexts = <({_Record? record, String text, bool isInAmount})>[];

  /// Something on the pages is in the columns of the template.
  var _hasCells = false;

  ParsedStatement read(List<UnpackedFile> files) {
    final file =
        files.where((file) => hasHeader(_template, file)).firstOrNull ??
        files.firstOrNull;

    final records = switch (file) {
      null => throw const Unreadable(UnreadableReason.wrongTemplate),
      PlainFile(:final bytes) => _ofTable(bytes),
      PdfFile(:final pages) => _ofPages(pages),
    };
    final days = [
      for (final _Record(:row, :date) in records)
        if (date != null && date.compareTo(_today) <= 0 && !_isForeign(row))
          date,
    ]..sort();
    final period = days.isEmpty ? null : (from: days.first, to: days.last);
    final (balance, ofBalance) = _balanceAfter == null
        ? (_balanceInColumn(records, period?.to), const <_Record>{})
        : _balanceInText(period?.to);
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
      if (ofBalance.contains(record)) continue;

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

    // The columns are somewhere else then. A month can have only a balance.
    if (file is PdfFile &&
        lines.isEmpty &&
        unparsed.isEmpty &&
        (balance == null || !_hasCells)) {
      throw const Unreadable(UnreadableReason.wrongTemplate);
    }

    return ParsedStatement(
      lines: lines,
      unparsed: unparsed,
      period: period,
      balance: balance,
    );
  }

  List<_Record> _ofTable(Uint8List bytes) {
    final text = decodeTable(bytes, _template.encoding!);
    if (text == null) throw const Unreadable(UnreadableReason.wrongTemplate);

    var (:above, :rows) = _split(text);
    if (above == null && rows.isEmpty) {
      throw const Unreadable(UnreadableReason.wrongTemplate);
    }

    if (above != null && rows.any(_isWider)) {
      final width = rows.map((row) => row.cells.length).reduce(max);
      final wide = _split(text, width);

      if (wide.rows.every(
        (row) => row.cells.length == width && !_hasCutAmount(row),
      )) {
        (:above, :rows) = wide;
        _width = width;
      }
    }

    for (final row in above ?? const <StatementRow>[]) {
      _findBalance(null, _textOf(row));
    }

    final records = [for (final row in rows) _recordOf(row)];
    for (final record in records) {
      _findBalance(record, _textOf(record.row));
    }

    return records;
  }

  /// The rows under the header and those above it, null without a header.
  ({List<StatementRow>? above, List<StatementRow> rows}) _split(
    String text, [
    int? width,
  ]) {
    final isHeader = headerTest(
      _template.header ?? '',
      _template.separator!.character,
    );
    List<StatementRow>? above;
    var rows = <StatementRow>[];

    for (final row in statementRows(_template, text, width: width ?? _width)) {
      if (above == null && rows.length < maxRowsToHeader && isHeader(row)) {
        above = rows;
        rows = [];
        continue;
      }

      rows.add(row);
      _checkCount(rows.length);
    }

    return (above: above, rows: rows);
  }

  /// An amount without quotes can be in two cells: `-5,50` or `1,234.50`.
  bool _hasCutAmount(StatementRow row) {
    if (_template.separator != ColumnSeparator.comma) return false;
    if (_template.decimal == DecimalSign.comma) return true;

    return [
      _template.amount,
      _template.expense,
      _template.income,
      _template.balance,
    ].nonNulls.any(
      (column) =>
          _thousands.hasMatch(_cell(row, column)) &&
          _threeDigits.hasMatch(_cell(row, column + 1)),
    );
  }

  /// What is neither a transaction nor a part of one is not a line: a page has
  /// much more text than its table.
  List<_Record> _ofPages(List<PdfPage> pages) {
    final records = <_Record>[];
    PageRow? last;
    // Has lines already, and the balance under them has not come.
    int? tablePage;

    for (final place in pageRows(pages, _template.columnStarts!)) {
      final record = _recordOf(place.row);
      _hasCells |= filledWidth(place.row.cells) > 0;
      // Also one that cannot be read: it must not get lost.
      final hasAmount = _amountText(place.row).contains(_digit);
      final isLine = record.date != null || hasAmount;

      final isShown = isLine || tablePage == place.page;

      if (_findBalance(isShown ? record : null, place.row.text)) {
        if (isShown) records.add(record);
        last = null;
        tablePage = null;
      } else if (isLine) {
        records.add(record);
        last = place;
        tablePage = place.page;
      } else if (last != null && _goesOn(last, place)) {
        records.last.description.addAll(record.description);
        last = place;
      } else if (tablePage == place.page &&
          (_hasOnlyDescription(place.row) ||
              _cell(place.row, _template.date).contains(_digit))) {
        // Too far from the line to be a part of it for sure, or with a day that
        // cannot be read.
        records.add(record);
        last = null;
      } else {
        last = null;
      }

      _checkCount(records.length);
    }

    return records;
  }

  /// [next] is right under [row] and has only a description.
  bool _goesOn(PageRow row, PageRow next) =>
      row.page == next.page &&
      next.top - row.bottom < next.bottom - next.top &&
      _hasOnlyDescription(next.row);

  bool _hasOnlyDescription(StatementRow row) =>
      _cell(row, _template.date).isEmpty &&
      _amountText(row).isEmpty &&
      _template.description.any((column) => _cell(row, column).isNotEmpty);

  static void _checkCount(int count) {
    if (count > maxImportLines) {
      throw const Unreadable(UnreadableReason.tooLarge);
    }
  }

  _Record _recordOf(StatementRow row) {
    final (amount, reason) = _isWider(row)
        ? (null, UnparsedReason.extraCells)
        : _amountOf(row);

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

      final found = _money(text);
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

    if (_isForeign(row)) isOther = true;

    if (amount == null && !isOther || isWrong && !isOther) {
      return (null, UnparsedReason.noAmount);
    }
    if (isOther) return (null, UnparsedReason.otherCurrency);

    return amount!.minor == 0
        ? (null, UnparsedReason.zeroAmount)
        : (amount, null);
  }

  /// Than the header: its cells are not in their columns.
  bool _isWider(StatementRow row) =>
      _width != null && filledWidth(row.cells) > _width!;

  /// The template says that the row is in another currency.
  bool _isForeign(StatementRow row) =>
      _template.currency != null &&
      !_isWider(row) &&
      !currenciesOf(_cell(row, _template.currency)).contains(_currency.code);

  ({Money? money, bool isOther}) _money(String text) {
    final found = statementAmount(text, _currency, _template.decimal);

    // `-5,50` without quotes is two cells of such a table, and `-5` can be the
    // first of them.
    return _template.separator == ColumnSeparator.comma &&
            _template.decimal == DecimalSign.comma &&
            !text.contains(',')
        ? (money: null, isOther: found.isOther)
        : found;
  }

  /// The balance of the newest line, if that is of the last day of the file.
  /// The lines in another currency are of another balance.
  StatementBalance? _balanceInColumn(List<_Record> records, LocalDate? last) {
    if (_template.balance == null) return null;

    final newest =
        (_template.balanceLine == BalanceLine.last ? records.reversed : records)
            // Such as a total under the table.
            .where(
              (record) =>
                  !_isForeign(record.row) &&
                  (record.date != null ||
                      _cell(record.row, _template.balance).isNotEmpty),
            )
            .firstOrNull;
    if (newest == null ||
        newest.date == null ||
        newest.date != last ||
        newest.reason == UnparsedReason.otherCurrency ||
        newest.reason == UnparsedReason.extraCells) {
      return null;
    }

    final amount = _money(_cell(newest.row, _template.balance)).money;

    return amount == null ? null : (amount: amount, date: last!);
  }

  static String _textOf(StatementRow row) => row.cells.join(' ');

  /// Whether a row with [rowText] can name the balance. A row with a day is a
  /// transaction, also when the day or the amount cannot be read. [record] is
  /// null for a row that is no line anyway.
  bool _findBalance(_Record? record, String rowText) {
    final after = _balanceAfter;
    final row = oneLine(rowText);
    final match = after?.firstMatch(row);
    if (after == null || match == null) return false;

    final text = row.substring(match.end);
    if (!text.contains(_digit)) return false;

    if (record != null) {
      final day = _cell(record.row, _template.date);
      if (day.contains(_digit) && !after.hasMatch(day)) return false;
    }

    final isInAmount =
        record != null && _amountText(record.row).contains(_digit);
    // `Transfer to balance; -9.00` is a transaction.
    if (isInAmount && match.start > 0) return false;

    _balanceTexts.add((record: record, text: text, isInAmount: isInAmount));

    return true;
  }

  /// At the end of the day that the text names, else of the [last] one, and the
  /// rows that it was taken from. Null when the statement has several.
  (StatementBalance?, Set<_Record>) _balanceInText(LocalDate? last) {
    const none = (null, <_Record>{});
    final found = <StatementBalance>{};
    final rows = <_Record>{};

    for (final (:record, :text, :isInAmount) in _balanceTexts) {
      final (day, rest) = _dates.take(text);
      final from = rest.indexOf(_number);
      // `Balance shop; -5.00` without a day is a transaction.
      if (from < 0 || isInAmount && rest.substring(0, from).contains(_letter)) {
        continue;
      }

      final amount = _money(rest.substring(from));
      if (amount.isOther) continue;

      final date = day ?? last;
      if (amount.money == null || date == null || date.compareTo(_today) > 0) {
        return none;
      }

      found.add((amount: amount.money!, date: date));
      if (record != null) rows.add(record);
    }

    return found.length == 1 ? (found.single, rows) : none;
  }
}

final _number = RegExp(r'[+\-−–]? ?(?:\p{Sc} ?)?\d', unicode: true);
final _letter = RegExp(r'\p{L}', unicode: true);
final _digit = RegExp(r'\d');
final _thousands = RegExp(r'^\D*\d{1,3}$');
final _threeDigits = RegExp(r'^\d{3}(?!\d)');
