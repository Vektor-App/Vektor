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

  /// The cells are not in their columns: which one is the amount is not clear.
  movedCells,

  /// The balance after it does not follow from the one before it.
  otherBalance,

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
    required this.hasOtherFiles,
  });

  final List<ImportLine> lines;
  final List<UnparsedLine> unparsed;

  /// From the first to the last date in the lines. Null: there is none.
  final ImportPeriod? period;

  /// Null also when it is not clear.
  final StatementBalance? balance;

  /// More of the files inside fit the template: only the first one is read.
  final bool hasOtherFiles;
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
      hasOtherFiles: result['hasOtherFiles']! as bool,
    );
  }

  /// The result in JSON.
  static Object perform(Map<String, Object?> json, List<Uint8List> bytes) {
    try {
      final ParsedStatement(
        :lines,
        :unparsed,
        :period,
        :balance,
        :hasOtherFiles,
      ) = _Reading(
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
        'hasOtherFiles': hasOtherFiles,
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

  /// The columns of a table, null for a PDF.
  late final _width = _template.fileType == StatementFileType.csv
      ? tableWidth(_template)
      : null;

  /// The cells of the header in the file, also the empty ones at its end.
  var _headerCells = 0;

  /// The cells that most rows with a day have.
  var _usualCells = 0;

  /// How many rows have them.
  var _usualRows = 0;

  /// The cells of the longest of them.
  var _mostCells = 0;

  /// The cells that most rows with the balance have, the most of them.
  var _wholeCells = 0;

  /// The columns before the amounts in which most rows have a number too, such
  /// as the amount in the currency of the shop.
  var _numbersBefore = const <int>{};

  /// The texts after [_balanceAfter], each with its row. `isInAmount`: the
  /// number is in the column of the amounts.
  final _balanceTexts = <({_Record? record, String text, bool isInAmount})>[];

  /// Something on the pages is in the columns of the template.
  var _hasCells = false;

  ParsedStatement read(List<UnpackedFile> files) {
    // Nothing would tell a cell that has moved.
    if (_template.fileType == StatementFileType.csv &&
        _template.header == null &&
        _template.columnCount == null) {
      throw const Unreadable(UnreadableReason.wrongTemplate);
    }

    final fitting = [
      for (final file in files)
        if (hasHeader(_template, file)) file,
    ];
    final candidates = fitting.isEmpty ? files : fitting;
    final file = candidates.firstOrNull;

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
    final doubtful = _otherBalances(records);
    final (balance, ofBalance) = _balanceAfter == null
        ? (_balanceInColumn(records, doubtful, period?.to), const <_Record>{})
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
              : doubtful.contains(record)
              ? UnparsedReason.otherBalance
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
      hasOtherFiles: candidates.length > 1,
    );
  }

  List<_Record> _ofTable(Uint8List bytes) {
    final text = decodeTable(bytes, _template.encoding!);
    if (text == null) throw const Unreadable(UnreadableReason.wrongTemplate);

    final (:above, :rows) = _split(text);
    if (above == null && rows.isEmpty) {
      throw const Unreadable(UnreadableReason.wrongTemplate);
    }

    _count(rows);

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
  ({List<StatementRow>? above, List<StatementRow> rows}) _split(String text) {
    final isHeader = headerTest(
      _template.header ?? '',
      _template.separator!.character,
    );
    List<StatementRow>? above;
    var rows = <StatementRow>[];

    for (final row in statementRows(_template, text, width: _width!)) {
      if (above == null && rows.length < maxRowsToHeader && isHeader(row)) {
        above = rows;
        rows = [];
        _headerCells = row.cells.length;
        continue;
      }

      rows.add(row);
      _checkCount(rows.length);
    }

    return (above: above, rows: rows);
  }

  void _count(List<StatementRow> rows) {
    final dated = rows
        .where((row) => _dates.read(_cell(row, _template.date)) != null)
        .toList();
    final counts = <int, int>{};
    for (final StatementRow(:cells) in dated) {
      counts[cells.length] = (counts[cells.length] ?? 0) + 1;
      _mostCells = max(_mostCells, cells.length);
    }

    // Of two the one with less cells.
    for (final MapEntry(key: cells, value: count) in counts.entries) {
      if (count < _usualRows || count == _usualRows && cells > _usualCells) {
        continue;
      }

      _usualRows = count;
      _usualCells = cells;
    }

    // One with the balance has all its cells.
    final whole = dated
        .where((row) => _cell(row, _template.balance).isNotEmpty)
        .toList();
    final wholeCounts = <int, int>{};
    for (final StatementRow(:cells) in whole) {
      wholeCounts[cells.length] = (wholeCounts[cells.length] ?? 0) + 1;
    }
    final most = wholeCounts.values.fold(0, max);
    _wholeCells = [
      for (final MapEntry(key: cells, value: count) in wholeCounts.entries)
        if (count == most) cells,
    ].fold(0, max);
    final of = whole.isEmpty ? dated : whole;
    _numbersBefore = {
      for (var column = 1; column < _amountColumns.reduce(min); column++)
        if (of.where((row) => _isNumber(_cell(row, column))).length * 2 >
            of.length)
          column,
    };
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
    final (amount, reason) = _isMoved(row)
        ? (null, UnparsedReason.movedCells)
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

  late final _amountColumns = [
    ?_template.amount,
    ?_template.expense,
    ?_template.income,
  ];

  /// The cells of the amounts are written as amounts are, not as a number in a
  /// text.
  bool _isWritten(StatementRow row) {
    final texts = _amountColumns
        .map((column) => _cell(row, column))
        .where((text) => text.contains(_digit) || text.contains(_letter));

    return texts.isNotEmpty && texts.every(_isWrittenAmount);
  }

  bool _isWrittenAmount(String text) =>
      text.contains(_digit) &&
      (_signAtStart.hasMatch(text) ||
          text.contains(_template.decimal == DecimalSign.comma ? ',' : '.'));

  /// An amount and nothing else.
  bool _isNumber(String text) {
    final (:money, :isOther) = statementAmount(
      text,
      _currency,
      _template.decimal,
    );

    return _isWrittenAmount(text) && (money != null || isOther);
  }

  /// A separator in a text without quotes, or a cell that the bank has left
  /// out, has moved the cells out of their columns.
  bool _isMoved(StatementRow row) {
    final width = _width;
    if (width == null) return false;

    final StatementRow(:cells) = row;

    return filledWidth(cells) > width ||
        _hasSplitAmount(cells) ||
        (cells.length > width
            ? _isLonger(row, width)
            : _lacksCell(row, min(width, _mostCells)));
  }

  /// The cells above [width] are empty: the bank ends its rows with a separator,
  /// or the last columns were empty before the cells have moved.
  bool _isLonger(StatementRow row, int width) {
    final StatementRow(:cells) = row;
    if (_hasUsualEnd(row, width)) return false;

    final isWritten = _isWritten(row);
    final hasNumberAfter = _amountColumns.any(
      (column) => cells
          .skip(column)
          .take(cells.length - width)
          .any((cell) => cell.contains(_digit)),
    );

    if (cells.length <= min(_headerCells, _usualCells)) {
      return hasNumberAfter && !isWritten;
    }
    if (!hasNumberAfter) return !isWritten && _amountText(row).isNotEmpty;

    return !isWritten || cells.length > width + 1 || cells.length > _usualCells;
  }

  /// The bank ends its rows so, and what is after the amount is the balance: a
  /// whole amount without a sign says nothing then.
  bool _hasUsualEnd(StatementRow row, int width) {
    final StatementRow(:cells) = row;
    if (_usualRows < 2 || cells.length > _usualCells) return false;

    final amounts = _amountColumns
        .map((column) => _cell(row, column))
        .where((text) => text.isNotEmpty);
    final balance = _cell(row, _template.balance);
    final last = _amountColumns.reduce(max);

    return amounts.isNotEmpty &&
        amounts.every((text) => _money(text).money != null) &&
        !_signAtStart.hasMatch(balance) &&
        !cells.indexed.any(
          (cell) =>
              cell.$1 >= last &&
              cell.$1 + 1 != _template.balance &&
              cell.$2.contains(_digit),
        );
  }

  /// The balance is not there, or an amount is before the column of them.
  bool _lacksCell(StatementRow row, int count) {
    if (_dates.read(_cell(row, _template.date)) == null) return false;

    final before = _amountColumns.reduce(min) - 1;
    final isShorter = row.cells.length < count;
    final hasNoBalance =
        _template.balance != null && _cell(row, _template.balance).isEmpty;

    // Also when the bank ends its rows with a separator.
    return hasNoBalance && (isShorter || row.cells.length < _wholeCells) ||
        isShorter &&
            before > 0 &&
            before != _template.date &&
            _isWrittenAmount(_cell(row, before)) ||
        (isShorter || hasNoBalance) &&
            [for (var i = 1; i <= before; i++) i].any(
              (column) =>
                  column != _template.date &&
                  (isShorter || !_numbersBefore.contains(column)) &&
                  _isNumber(_cell(row, column)),
            );
  }

  /// `-1,234.50` without quotes is two cells of a table with commas.
  bool _hasSplitAmount(List<String> cells) =>
      _template.separator == ColumnSeparator.comma &&
      _template.decimal == DecimalSign.point &&
      _amountColumns.any(
        (column) =>
            column < cells.length &&
            _beforeGroup.hasMatch(cells[column - 1]) &&
            _group.hasMatch(cells[column]),
      );

  /// The template says that the row is in another currency.
  bool _isForeign(StatementRow row) =>
      _template.currency != null &&
      !_isMoved(row) &&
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

  /// The lines whose balance is not the one before them with their amount, when
  /// the others show that the bank counts so. In any order within a day.
  Set<_Record> _otherBalances(List<_Record> records) {
    if (_template.balance == null) return const {};

    int? balanceOf(_Record record) =>
        record.date == null || record.reason != null
        ? null
        : _money(_cell(record.row, _template.balance)).money?.minor;

    final own = records.where((record) => !_isForeign(record.row)).toList();
    if (_isOfDays(own, balanceOf)) return const {};

    final all = own.map(balanceOf).nonNulls.toSet();
    final found = <_Record>{};
    var good = 0;
    var bad = 0;
    // Nothing is known of what was before the first line, which can be any of
    // the first day.
    LocalDate? day;
    _Record? first;
    _Record? last;

    for (final record
        in _template.balanceLine == BalanceLine.last ? own : own.reversed) {
      final after = balanceOf(record);
      if (after == null) {
        last = null;
        continue;
      }

      day ??= record.date;

      if (all.contains(after - record.amount!.minor)) {
        good++;
      } else if (first == null && record.date == day) {
        first = record;
      } else if (last != null && !found.contains(last)) {
        bad++;
        found.add(record);
        // One of the two.
        if (last == first) found.add(last);
      }

      last = record;
    }

    return good >= bad ? found : const {};
  }

  /// Every line of a day has the same balance, the one at its end: an amount
  /// changes it, so it is not the balance after the line.
  static bool _isOfDays(
    List<_Record> records,
    int? Function(_Record record) balanceOf,
  ) {
    final balances = <LocalDate, int>{};
    var hasTwo = false;

    for (final record in records) {
      final balance = balanceOf(record);
      if (balance == null) continue;

      final known = balances[record.date!];
      if (known != null && known != balance) return false;

      hasTwo |= known != null;
      balances[record.date!] = balance;
    }

    return hasTwo;
  }

  /// The balance of the newest line, if that is of the last day of the file.
  /// The lines in another currency are of another balance.
  StatementBalance? _balanceInColumn(
    List<_Record> records,
    Set<_Record> doubtful,
    LocalDate? last,
  ) {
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
        newest.reason == UnparsedReason.movedCells ||
        doubtful.contains(newest)) {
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
final _signAtStart = RegExp(r'^[+\-−–]');
final _beforeGroup = RegExp(r'^[^\d.]*\d{1,3}\s*$');
final _group = RegExp(r'^\d{3}(?!\d)');
