import 'dart:math';
import 'dart:typed_data';

import 'package:vektor_core/vektor_core.dart';

import '../import/container_unpacker.dart';
import '../import/pdf_reader.dart';
import '../import/unpack_task.dart';
import 'amount_text.dart';
import 'column_words.dart';
import 'parse_runner.dart';
import 'statement_parser.dart';
import 'statement_text.dart';
import 'table_rows.dart';
import 'template_matcher.dart';

/// The JSON of a [StatementTemplate], also of one that is not filled in yet.
typedef StatementFields = Map<String, Object?>;

/// Null while a field is missing.
StatementTemplate? statementTemplateOf(StatementFields fields) {
  try {
    return Template.fromJson(fields) as StatementTemplate;
  } on DomainError {
    return null;
  }
}

/// The fields that are missing or wrong.
Set<String> wrongFields(StatementFields fields) => switch (statementTemplateOf(
  fields,
)) {
  final template? => {
    for (final error in TemplateValidator.validate(template)) error.field,
  },
  null => {
    for (final field in const ['decimal', 'dateFormat', 'date', 'description'])
      if (fields[field] == null) field,
    if (fields['amount'] == null && fields['expense'] == null) 'amount',
    if (fields['amount'] != null && fields['sign'] == null) 'sign',
    // 0 is a column that is not chosen yet.
    for (final field in const ['expense', 'income'])
      if (fields[field] == 0) field,
    if (fields['header'] == null && fields['fileName'] == null) 'header',
  },
};

/// Whether the header of a table has only names of columns. Another one can have
/// a name or a number of the user.
bool hasKnownHeader(StatementFields fields) {
  final header = fields['header'] as String?;
  final separator = ColumnSeparator.values.asNameMap()[fields['separator']];
  if (header == null || separator == null) return true;

  return areColumnNames(
    tableRows(header, separator.character).firstOrNull?.cells ?? const [],
  );
}

/// A column of the file. The [name] is empty when nothing says it.
typedef StatementColumn = ({String name, List<String> samples});

/// The table of a PDF: its place among the files, and where it begins.
typedef StatementPage = ({int file, int page, double top});

/// What a template that is being made does with a file of the user.
class StatementTrial {
  const StatementTrial({
    required this.fields,
    required this.types,
    required this.columns,
    required this.headers,
    required this.page,
    required this.statement,
    required this.error,
    required this.isRecognized,
    required this.linesWithoutBalance,
    required this.hasCurrencies,
    required this.hasBalance,
  });

  /// The template, with what only the file tells.
  final StatementFields fields;

  /// Of the files inside.
  final List<StatementFileType> types;
  final List<StatementColumn> columns;

  /// The rows of a table that can have the names of the columns.
  final List<String> headers;

  /// Null for a table.
  final StatementPage? page;

  /// Null when a field is missing or there is an [error].
  final ParsedStatement? statement;
  final UnreadableReason? error;

  /// The template would be found by this file.
  final bool isRecognized;

  /// How many lines are read without the column of the balance. Null: it is not
  /// in doubt.
  final int? linesWithoutBalance;

  /// Several columns have a currency: each can be that of another amount.
  final bool hasCurrencies;

  /// A column that the template does not read looks like the balance.
  final bool hasBalance;
}

/// Tries the [StatementFields] on the files of a statement. Without them it
/// makes the first ones: only what the file says clearly, the rest is missing.
/// The result is null when there is nothing to read in the files.
class StatementTrialTask extends ParseTask<StatementTrial?> {
  const StatementTrialTask(
    this._files, {
    required this._fileName,
    required this._currency,
    required this._today,
    this._fields,
    this._type,
  });

  static const type = 'statementTrial';

  final List<UnpackedFile> _files;
  final String _fileName;
  final Currency _currency;
  final LocalDate _today;
  final StatementFields? _fields;

  /// Of the file to make the first fields from. Null: any.
  final StatementFileType? _type;

  @override
  Map<String, Object?> toJson() => {
    'type': type,
    'unpacked': UnpackTask.writeFiles(_files),
    'fileName': _fileName,
    'currency': _currency.code,
    'today': '$_today',
    'fields': _fields,
    'fileType': _type?.name,
  };

  @override
  List<Uint8List> get files => UnpackTask.bytesOf(_files);

  @override
  StatementTrial? readResult(Object? json, List<Uint8List> files) {
    if (json == null) return null;

    final result = json as Map<String, Object?>;
    final fields = result['fields']! as StatementFields;
    ParsedStatement? statement;
    UnreadableReason? error;

    if (result['statement'] case final read?) {
      try {
        statement = StatementTask(
          statementTemplateOf(fields)!,
          _files,
          _currency,
          _today,
        ).readResult(read, files);
      } on Unreadable catch (e) {
        error = e.reason;
      }
    }

    return StatementTrial(
      fields: fields,
      types: [
        for (final name in result['types']! as List<Object?>)
          StatementFileType.values.byName(name! as String),
      ],
      columns: [
        for (final column in result['columns']! as List<Object?>)
          if (column case [final String name, final List<Object?> samples])
            (name: name, samples: samples.cast()),
      ],
      headers: (result['headers']! as List<Object?>).cast(),
      page: switch (result['page']) {
        [final int file, final int page, final num top] => (
          file: file,
          page: page,
          top: top.toDouble(),
        ),
        _ => null,
      },
      statement: statement,
      error: error,
      isRecognized: result['isRecognized']! as bool,
      linesWithoutBalance: result['linesWithoutBalance'] as int?,
      hasCurrencies: result['hasCurrencies']! as bool,
      hasBalance: result['hasBalance']! as bool,
    );
  }

  static Object? perform(Map<String, Object?> json, List<Uint8List> bytes) {
    final files = UnpackTask.readFiles(json['unpacked'], bytes);
    final currency = currencies[json['currency']]!;
    final today = LocalDate.parse(json['today']! as String);

    Map<String, Object?> read(StatementTemplate template) {
      final task = StatementTask(template, files, currency, today);

      return StatementTask.perform(task.toJson(), task.files)
          as Map<String, Object?>;
    }

    final types = {
      for (final file in files)
        if (file case PlainFile())
          StatementFileType.csv
        else if (file case PdfFile(:final pages)
            when pages.any((page) => page.runs.isNotEmpty))
          StatementFileType.pdf,
    };
    final layout = switch (json['fields']) {
      final StatementFields fields => _Layout.of(fields, files),
      _ => _Layout.draft(files, currency, type: json['fileType'] as String?),
    };
    if (layout == null) return null;

    final fields = layout.fields;
    final template = wrongFields(fields).isEmpty
        ? statementTemplateOf(fields)
        : null;
    final statement = template == null ? null : read(template);
    int? without;

    if (template?.balance != null &&
        (statement!['unparsed'] as List<Object?>? ?? const []).any(
          (line) => _ofBalance.contains((line! as List<Object?>).last),
        )) {
      final rest = read(
        statementTemplateOf({...fields}..removeWhere(_isBalance))!,
      );
      without = (rest['lines'] as List<Object?>?)?.length;
    }

    return {
      'fields': fields,
      'types': [for (final type in types) type.name],
      'columns': [
        for (final (:name, :samples) in layout.columns) [name, samples],
      ],
      'headers': layout.headers,
      'page': switch (layout._place) {
        null => null,
        (:final page, :final top) => [files.indexOf(layout._file!), page, top],
      },
      'statement': statement,
      'isRecognized': template == null || _finds(template, files, json),
      'linesWithoutBalance': without,
      'hasCurrencies': _Layout._currencyColumns(layout._rows).length > 1,
      'hasBalance': layout._hasOtherBalance(currency),
    };
  }

  static bool _finds(
    StatementTemplate template,
    List<UnpackedFile> files,
    Map<String, Object?> json,
  ) {
    final task = MatchTask([template], files, json['fileName']! as String);

    return MatchTask.perform(task.toJson(), task.files).isNotEmpty;
  }

  static final _ofBalance = {
    UnparsedReason.movedCells.name,
    UnparsedReason.otherBalance.name,
  };

  static bool _isBalance(String field, Object? _) =>
      field == 'balance' || field == 'balanceLine';
}

/// What a row says of the balance after it.
typedef _Counted = ({int? amount, int? balance});

StatementFileType _typeOf(UnpackedFile file) => switch (file) {
  PlainFile() => StatementFileType.csv,
  PdfFile() => StatementFileType.pdf,
};

/// What the file is like: its columns, and the rows with a day in them.
class _Layout {
  const _Layout(
    this.fields,
    this.columns, {
    this._rows = const [],
    this.headers = const [],
    this._dated = 0,
    this._file,
    this._place,
  });

  final StatementFields fields;
  final List<StatementColumn> columns;

  /// Those with a day, if there are any.
  final List<StatementRow> _rows;
  final List<String> headers;

  /// How many rows of it have a day.
  final int _dated;
  final UnpackedFile? _file;

  /// Of the first of these rows, only in a PDF.
  final ({int page, double top})? _place;

  static const _maxHeaders = 20;
  static const _maxSamples = 3;

  /// Of the file with the most days, null when no file has a text.
  static _Layout? draft(
    List<UnpackedFile> files,
    Currency currency, {
    required String? type,
  }) => _best([
    for (final file in files)
      if (type == null || type == _typeOf(file).name)
        ?switch (file) {
          PlainFile() => _draftOfTable(file, currency),
          PdfFile() => _draftOfPages(file, currency),
        },
  ]);

  static _Layout? _best(List<_Layout> layouts) => layouts.fold(
    null,
    (best, next) => best == null || next._dated > best._dated ? next : best,
  );

  /// Of the same file that the parser takes.
  static _Layout of(StatementFields fields, List<UnpackedFile> files) {
    final ofType = [
      for (final file in files)
        if (_typeOf(file).name == fields['fileType']) file,
    ];
    // It is looked for by the header, and that needs no other field.
    final template = statementTemplateOf({
      'decimal': DecimalSign.point.name,
      'dateFormat': statementDateFormats.first,
      'date': 1,
      'description': const [1],
      ...fields,
    });
    final fitting = ofType.where(
      (file) =>
          template?.header != null &&
          wrongFields(fields).intersection(_ofReading).isEmpty &&
          hasHeader(template!, file),
    );

    return _best([
          for (final file in fitting.isEmpty ? ofType : fitting.take(1))
            switch (file) {
              PlainFile() => _ofTable(fields, file),
              PdfFile() => _ofPages(fields, file),
            },
        ]) ??
        _Layout(fields, const []);
  }

  /// Without them a table cannot be opened.
  static const _ofReading = {'encoding', 'separator'};

  static bool Function(List<String> cells) _dayTest(StatementFields fields) {
    final format = fields['dateFormat'] as String?;
    final column = fields['date'] as int?;
    if (format == null || column == null || column < 1) return (_) => false;

    final dates = StatementDates(format, _lastDay);

    return (cells) =>
        column <= cells.length && dates.read(cells[column - 1]) != null;
  }

  static _Layout _ofTable(StatementFields fields, PlainFile file) {
    final encoding = TextEncoding.values.asNameMap()[fields['encoding']];
    final separator = ColumnSeparator.values
        .asNameMap()[fields['separator']]
        ?.character;
    final text = encoding == null ? null : decodeTable(file.bytes, encoding);
    if (text == null || separator == null) return _Layout(fields, const []);

    final rows = _tableRows(text, separator);
    final header = fields['header'] as String?;
    final at = header == null
        ? -1
        : rows
              .take(maxRowsToHeader)
              .toList()
              .indexWhere(headerTest(header, separator));
    final below = rows.skip(at + 1).toList();
    final isDated = _dayTest(fields);
    final dated = [
      for (final row in below)
        if (isDated(row.cells)) row,
    ];
    final shown = dated.isEmpty ? below : dated;

    return _Layout(
      {
        for (final MapEntry(:key, :value) in fields.entries)
          if (key != 'columnCount') key: value,
        if (header == null) 'columnCount': _countOf(fields, shown),
      },
      _columnsOf(shown, at < 0 ? null : rows[at]),
      rows: shown,
      headers: _headersIn(rows),
      dated: dated.length,
      file: file,
    );
  }

  static _Layout _ofPages(StatementFields fields, PdfFile file) {
    final starts = (fields['columnStarts'] as List<Object?>? ?? const [])
        .cast<int>();
    final isDated = _dayTest(fields);

    return _tableOnPages(
      fields,
      file,
      pageRows(file.pages, starts).toList(),
      isDated,
    );
  }

  static _Layout _tableOnPages(
    StatementFields fields,
    PdfFile file,
    List<PageRow> rows,
    bool Function(List<String> cells) isDated,
  ) {
    final at = rows.indexWhere((row) => isDated(row.row.cells));
    final table = [
      for (final (:row, page: _, top: _, bottom: _) in rows)
        if (at < 0 || isDated(row.cells)) row,
    ];
    final first = rows.elementAtOrNull(max(0, at));

    return _Layout(
      fields,
      _columnsOf(table, at < 1 ? null : rows[at - 1].row),
      rows: table,
      dated: at < 0 ? 0 : table.length,
      file: file,
      place: first == null ? null : (page: first.page, top: first.top),
    );
  }

  static _Layout? _draftOfTable(PlainFile file, Currency currency) {
    final (encoding, text) = _decode(file.bytes);
    if (text == null) return null;

    var best = (separator: ColumnSeparator.semicolon, count: -1);
    var rows = const <StatementRow>[];

    for (final separator in ColumnSeparator.values) {
      final all = _tableRows(text, separator.character);
      final width = _usualCells(all);
      final count = width < 2
          ? 0
          : all.where((row) => row.cells.length == width).length;
      if (count <= best.count) continue;

      best = (separator: separator, count: count);
      rows = all;
    }
    if (rows.isEmpty) return null;

    final days = _Days.find([for (final row in rows) row.cells]);
    final dated = days == null
        ? rows
        : rows.where((row) => days.isIn(row.cells)).toList();
    final first = days == null
        ? rows.length
        : rows.indexWhere((row) => days.isIn(row.cells));
    final above = days == null
        ? const <StatementRow>[]
        : rows
              .take(min(first, maxRowsToHeader))
              .where(_isHeader)
              // Above the table there are the name and the account.
              .where((row) => row.cells.length + 1 >= _widthOf(dated))
              .toList();
    // Another one can be of the user, and the header leaves the device: only the
    // user chooses it.
    final header = above
        .where((row) => areColumnNames(row.cells))
        .fold<StatementRow?>(
          null,
          (best, next) =>
              best != null && filledWidth(best.cells) > filledWidth(next.cells)
              ? best
              : next,
        );

    return _Layout(
      {
        'kind': 'statement',
        'fileType': StatementFileType.csv.name,
        'header': ?header?.text,
        'encoding': encoding.name,
        'separator': best.separator.name,
        if (header == null) 'columnCount': _widthOf(dated),
        if (days != null)
          ..._found(
            dated,
            days,
            currency,
            header: header,
            // These stay here.
            names: (header ?? above.lastOrNull)?.cells ?? const [],
          ),
      },
      _columnsOf(dated, header),
      rows: dated,
      headers: _headersIn(rows),
      dated: days == null ? 0 : dated.length,
      file: file,
    );
  }

  static _Layout? _draftOfPages(PdfFile file, Currency currency) {
    final pages = file.pages;
    if (pages.every((page) => page.runs.isEmpty)) return null;

    final rows = pageRows(pages, const []).toList();
    final byText = _Days.find([
      for (final (:row, page: _, top: _, bottom: _) in rows) [row.text],
    ]);
    final dated = byText == null
        ? const <PageRow>[]
        : rows.where((row) => byText.isIn([row.row.text])).toList();
    final starts = dated.isEmpty ? const [0] : _startsOf(pages, dated);
    final cells = pageRows(pages, starts).toList();
    final days = byText == null
        ? null
        : _Days.find([
            for (final (:row, page: _, top: _, bottom: _) in cells) row.cells,
          ]);

    return _tableOnPages(
      {
        'kind': 'statement',
        'fileType': StatementFileType.pdf.name,
        'columnStarts': starts,
        if (days != null)
          ..._found(
            [
              for (final (:row, page: _, top: _, bottom: _) in cells)
                if (days.isIn(row.cells)) row,
            ],
            days,
            currency,
            names:
                cells
                    .takeWhile((row) => !days.isIn(row.row.cells))
                    .map((row) => row.row.cells)
                    .lastOrNull ??
                const [],
          ),
      },
      file,
      cells,
      days == null ? (_) => false : days.isIn,
    );
  }

  /// In the middle of the gaps that no row with a day has a text in. The first
  /// page of the table tells it: the others have the same columns.
  static List<int> _startsOf(List<PdfPage> pages, List<PageRow> dated) {
    final runs = [
      for (final (row: _, :page, :top, :bottom) in dated)
        if (page == dated.first.page)
          for (final run in pages[page].runs)
            if ((run.top + run.bottom) / 2 case final middle
                when middle >= top && middle <= bottom)
              run,
    ]..sort((a, b) => a.left.compareTo(b.left));
    final starts = [max(0, runs.first.left.floor() - 2)];
    var right = runs.first.right;

    for (final run in runs) {
      if (run.left - right > _gap && starts.length < maxStatementColumns) {
        starts.add(((right + run.left) / 2).round());
      }
      right = max(right, run.right);
    }

    return starts;
  }

  /// In points: wider than between two words.
  static const _gap = 6;

  /// Only what is clear in the rows with a day. What can be in two columns is
  /// left to the user: a wrong one reads other amounts without a word. The
  /// [names] of the columns say more than what is in them, unless two of them say
  /// the same or the balances show that it is not so.
  static StatementFields _found(
    List<StatementRow> rows,
    _Days days,
    Currency currency, {
    required List<String> names,
    StatementRow? header,
  }) {
    // Without the names an income can be in a column that most rows do not have.
    final width = header == null ? _fullWidthOf(rows) : _widthIn(rows, header);
    final usual = header == null ? _widthOf(rows) : width;
    final cells = [
      for (final row in rows)
        // Another one can have moved cells.
        if (filledWidth(row.cells) <= width)
          [
            for (var i = 0; i < width; i++)
              i < row.cells.length ? oneLine(row.cells[i]) : '',
          ],
    ];
    Iterable<String> texts(int column) =>
        cells.map((row) => row[column - 1]).where((text) => text.isNotEmpty);
    bool isMostly(int column, bool Function(String text) test) =>
        texts(column).where(test).length * 2 > texts(column).length;

    // In a row that is longer than the names each can be of another column.
    final isNamed = _widthOf(rows) <= filledWidth(names);
    List<int> named(RegExp name) => [
      if (isNamed)
        for (final (i, text) in names.indexed)
          if (i < width && name.hasMatch(oneLine(text))) i + 1,
    ];

    final daysIn = {
      for (var column = 1; column <= width; column++)
        if (column == days.column || isMostly(column, days.isDay)) column,
    };
    // Such as the day of the booking, also when few rows have one.
    final isDayClear = cells.every(
      (row) => row.indexed.every(
        (cell) =>
            !days.isDay(cell.$2) ||
            days.format == 'dd.MM' && !daysIn.contains(cell.$1 + 1) ||
            cell.$2 == row[days.column - 1],
      ),
    );
    final date = switch (named(_dateName)) {
      [] => isDayClear ? days.column : null,
      [final column]
          when daysIn.contains(column) &&
              (isDayClear || !_bookedName.hasMatch(names[column - 1])) &&
              texts(column).where(days.isDay).every(days.reads) =>
        column,
      _ => null,
    };
    final rest = [
      for (var column = 1; column <= width; column++)
        if (texts(column).isNotEmpty && !daysIn.contains(column)) column,
    ];

    final decimal = _decimalOf([for (final column in rest) ...texts(column)]);
    Money? moneyOf(String text) =>
        decimal == null ? null : statementAmount(text, currency, decimal).money;
    // Also of another currency, or with a word at it.
    final numbers = [
      for (final column in rest)
        if (isMostly(
          column,
          (text) =>
              _fraction.hasMatch(text) ||
              decimal != null &&
                  switch (statementAmount(text, currency, decimal)) {
                    (:final money, :final isOther) => money != null || isOther,
                  },
        ))
          column,
    ];
    // Such as `23 kr.`, which nothing here reads: the amounts can be there.
    final likeNumbers = {
      ...numbers,
      for (final column in rest)
        if (isMostly(column, _isLikeNumber)) column,
    };
    final codes = _currencyColumns(rows);
    final balances = named(_balanceName);
    final usualCells = _usualCells(rows);
    final whole = rows.where((row) => row.cells.length == usualCells);
    // It can say what is an expense, and a minus is then of a refund.
    final hasKinds = named(_kindName).isNotEmpty;
    final byName = _namedAmount(
      cells,
      moneyOf,
      // In another row the minus can be of a cell that has moved.
      isSigned: (column) =>
          whole.length * 2 > rows.length &&
          column <= usualCells &&
          whole.any(
            (row) =>
                moneyOf(oneLine(row.cells[column - 1]))?.isNegative ?? false,
          ),
      numbers: numbers,
      hasUnread: likeNumbers.any(
        (column) =>
            !numbers.contains(column) &&
            isMostly(column, _markedNumber.hasMatch),
      ),
      balances: balances,
      fees: [...named(_feeName), ...named(_rateName)],
      hasKinds: hasKinds,
      expenses: named(_expenseName),
      incomes: named(_incomeName),
      amounts: named(_amountName)
          .where((column) => !codes.contains(column))
          .where((column) => !_feeName.hasMatch(names[column - 1]))
          .toList(),
    );
    final amounts =
        <({int column, Map<int, BalanceLine> balances})>[
              for (final column in numbers)
                if (column <= usual &&
                    !balances.contains(column) &&
                    texts(column).every((text) => moneyOf(text) != null) &&
                    texts(column).any(_fraction.hasMatch) &&
                    texts(column).any((text) => moneyOf(text)!.isNegative))
                  (
                    column: column,
                    balances: {
                      for (final other in likeNumbers)
                        if (other != column)
                          other: ?_balanceLine([
                            for (final row in cells)
                              (
                                amount: moneyOf(row[column - 1])?.minor,
                                balance: moneyOf(row[other - 1])?.minor,
                              ),
                          ]),
                    },
                  ),
            ]
            .where((found) => found.balances.length == likeNumbers.length - 1)
            .toList();
    final amount = amounts.length == 1 ? amounts.single : null;
    final words = [
      for (final column in rest)
        if (!codes.contains(column) &&
            !numbers.contains(column) &&
            texts(column).any(_letters.hasMatch))
          column,
    ];
    final descriptions = switch (named(_descriptionName)) {
      [] => words.length == 1 && words.single <= usual ? words : null,
      [final column] when words.contains(column) => [column],
      _ => null,
    };

    return {
      'decimal': ?decimal?.name,
      'dateFormat': ?days.format,
      'date': ?date,
      'description': ?descriptions,
      // Of which currency an amount is only the user knows then.
      if (codes.length < 2)
        if (byName != null)
          ...byName
        else if (amount != null) ...{
          'amount': amount.column,
          if (!hasKinds || amount.balances.isNotEmpty)
            'sign': AmountSign.minusIsExpense.name,
          if (amount.balances.entries.singleOrNull
              case MapEntry(:final key, :final value)?) ...{
            'balance': key,
            'balanceLine': value.name,
          },
        },
      if (codes.length == 1 && codes.single <= usual) 'currency': codes.single,
    };
  }

  /// The fields of the amount and of the balance that the names of the columns
  /// say. Null when no name says it, empty when two do or the balances show that
  /// it is not so.
  static StatementFields? _namedAmount(
    List<List<String>> cells,
    Money? Function(String text) moneyOf, {
    required bool Function(int column) isSigned,
    required List<int> numbers,
    required bool hasUnread,
    required List<int> balances,
    required List<int> fees,
    required bool hasKinds,
    required List<int> expenses,
    required List<int> incomes,
    required List<int> amounts,
  }) {
    final hasTwo = expenses.isNotEmpty || incomes.isNotEmpty;
    // "Debit amount" is not one more amount.
    final sums = amounts
        .where((column) => !expenses.contains(column))
        .where((column) => !incomes.contains(column));
    if (!hasTwo && sums.isEmpty) return null;

    final columns = [...sums, ...expenses, ...incomes];
    if (hasTwo
        ? sums.isNotEmpty ||
              expenses.length != 1 ||
              incomes.length != 1 ||
              expenses.single == incomes.single
        : columns.length != 1) {
      return const {};
    }

    int? minorIn(List<String> row, int column) =>
        moneyOf(row[column - 1])?.minor;
    int? amountOf(List<String> row) {
      if (!hasTwo) return minorIn(row, columns.single);

      return _ofTwo([
        for (final column in columns)
          row[column - 1].isEmpty ? 0 : minorIn(row, column),
      ]);
    }

    List<_Counted> counted(int? Function(List<String>) amountOf, int balance) =>
        [
          for (final row in cells)
            (amount: amountOf(row), balance: minorIn(row, balance)),
        ];
    bool isWrong(int column) =>
        balances.contains(column) ||
        !numbers.contains(column) &&
            cells.any((row) => row[column - 1].isNotEmpty) ||
        // Of another currency, when another column can have that of the account.
        numbers.any((other) => ![...columns, ...balances].contains(other)) &&
            cells.any(
              (row) =>
                  minorIn(row, column) == null &&
                  _letters.hasMatch(row[column - 1]),
            ) ||
        // It is a balance itself.
        numbers.any(
          (other) =>
              !columns.contains(other) &&
              _isChangedBy(counted((row) => minorIn(row, other), column)),
        );
    final shown = [
      for (final balance in balances)
        (
          isSame: _follow(counted(amountOf, balance)),
          isOpposite: _follow(_opposite(counted(amountOf, balance))),
        ),
    ];
    bool hasMinus(int column) =>
        cells.any((row) => (minorIn(row, column) ?? 0) < 0);

    final lines = {
      for (final column in balances.isEmpty ? numbers : balances)
        if (!columns.contains(column))
          column: ?_balanceLine(counted(amountOf, column)),
    };
    final isProven =
        lines.isNotEmpty || shown.any((shown) => shown.isSame == true);

    /// Has amounts of its own, such as those in the other currency. Without a
    /// minus only while no balance says that the named ones are right.
    bool isOther(int column) =>
        ![...columns, ...balances, ...fees].contains(column) &&
        (hasMinus(column) ||
            !isProven &&
                cells.any((row) => _fraction.hasMatch(row[column - 1]))) &&
        _follow(counted(amountOf, column)) != true &&
        cells.any(
          (row) => switch ((amountOf(row), minorIn(row, column))) {
            (final amount?, final other?) => amount.abs() != other.abs(),
            _ => false,
          },
        );
    if (columns.any(isWrong) ||
        numbers.any(isOther) ||
        // These can be the amounts, and nothing checks the name then.
        hasUnread ||
        hasTwo && hasMinus(incomes.single) ||
        shown.isNotEmpty &&
            shown.every(
              (shown) =>
                  shown.isSame == false &&
                  (hasTwo || shown.isOpposite == false),
            )) {
      return const {};
    }

    return {
      if (hasTwo) ...{
        'expense': expenses.single,
        'income': incomes.single,
      } else ...{
        'amount': columns.single,
        if (isSigned(columns.single) &&
            (!hasKinds || isProven) &&
            !shown.any((shown) => shown.isOpposite == true))
          'sign': AmountSign.minusIsExpense.name,
      },
      if (balances.length < 2)
        if (lines.entries.singleOrNull
            case MapEntry(:final key, :final value)?) ...{
          'balance': key,
          'balanceLine': value.name,
        },
    };
  }

  /// Of the column of the expenses and that of the incomes, 0 for an empty cell.
  static int? _ofTwo(List<int?> minors) => switch (minors) {
    [final int expense, final int income] =>
      expense == 0 ? income : 0 - expense.abs(),
    _ => null,
  };

  static List<_Counted> _opposite(List<_Counted> rows) => [
    for (final (:amount, :balance) in rows)
      (amount: amount == null ? null : 0 - amount, balance: balance),
  ];

  /// By its name, or because it changes by the amounts that the [fields] say.
  bool _hasOtherBalance(Currency currency) {
    if (fields['balance'] != null || fields['balanceAfter'] != null) {
      return false;
    }
    if (columns.any((column) => _balanceName.hasMatch(column.name))) {
      return true;
    }

    final decimal = DecimalSign.values.asNameMap()[fields['decimal']];
    final amounts = switch (fields) {
      {'amount': final int column} => [column],
      {'expense': final int expense, 'income': final int income} => [
        expense,
        income,
      ],
      _ => const <int>[],
    };
    if (decimal == null || amounts.isEmpty || amounts.any((i) => i < 1)) {
      return false;
    }

    String cell(StatementRow row, int column) =>
        column <= row.cells.length ? row.cells[column - 1] : '';
    int? minorIn(StatementRow row, int column) =>
        statementAmount(cell(row, column), currency, decimal).money?.minor;

    return Iterable<int>.generate(
      columns.length,
      (i) => i + 1,
    ).where((column) => !amounts.contains(column)).any((column) {
      final rows = [
        for (final row in _rows)
          (
            amount: amounts.length == 1
                ? minorIn(row, amounts.single)
                : _ofTwo([
                    for (final amount in amounts)
                      oneLine(cell(row, amount)).isEmpty
                          ? 0
                          : minorIn(row, amount),
                  ]),
            balance: minorIn(row, column),
          ),
      ];

      return _follow(rows) == true || _follow(_opposite(rows)) == true;
    });
  }

  /// The balances change by the amounts, whatever sign these have. Not in every
  /// row: one can have moved cells.
  static bool _isChangedBy(List<_Counted> rows) {
    bool isMostly(Iterable<_Counted> rows) {
      var same = 0;
      var other = 0;
      int? last;

      for (final (:amount, :balance) in rows) {
        if (last != null && balance != null && amount != null && amount != 0) {
          (balance - last).abs() == amount.abs() ? same++ : other++;
        }
        last = balance;
      }

      return same > 0 && same >= other;
    }

    return isMostly(rows) || isMostly(rows.reversed);
  }

  /// Whether each balance that is there is the one before it with the amounts
  /// between them, from the first row or from the last. Null when nothing shows
  /// it.
  static bool? _follow(List<_Counted> rows) {
    bool? isShown(Iterable<_Counted> rows) {
      bool? isShown;
      int? last;
      int? sum = 0;

      for (final (:amount, :balance) in rows) {
        sum = sum == null || amount == null ? null : sum + amount;
        if (balance == null) continue;

        if (last != null && sum != null) {
          if (last + sum != balance) return false;
          if (sum != 0) isShown = true;
        }
        last = balance;
        sum = 0;
      }

      return isShown;
    }

    final fromFirst = isShown(rows);
    final fromLast = isShown(rows.reversed);

    return fromFirst == true || fromLast == true
        ? true
        : fromFirst == false && fromLast == false
        ? false
        : null;
  }

  /// Those with only the names of currencies.
  static List<int> _currencyColumns(List<StatementRow> rows) => [
    for (var i = 0; i < _fullWidthOf(rows); i++)
      if ([
            for (final row in rows)
              if (i < row.cells.length)
                if (oneLine(row.cells[i]) case final text when text.isNotEmpty)
                  currenciesOf(text).isNotEmpty,
          ]
          case final found
          when found.where((isOne) => isOne).length * 2 > found.length)
        i + 1,
  ];

  /// It begins with a digit, also after a sign and a currency.
  static bool _isLikeNumber(String text) =>
      switch (_numberStart.firstMatch(text)) {
        null => false,
        final start =>
          !_time.hasMatch(text) &&
              (start[1]!.isEmpty ||
                  currenciesOf(start[1]!).isNotEmpty ||
                  _markedNumber.hasMatch(text)),
      };

  /// Null when both are there, or none.
  static DecimalSign? _decimalOf(List<String> texts) {
    final signs = {for (final text in texts) ?_fraction.firstMatch(text)?[1]};

    return signs.length != 1
        ? null
        : signs.single == ','
        ? DecimalSign.comma
        : DecimalSign.point;
  }

  /// Where the newest balance is, when each balance is the one before it with
  /// the amount. Null when it is not so, or when no amount shows it.
  static BalanceLine? _balanceLine(List<_Counted> rows) {
    bool follow(Iterable<_Counted> rows) {
      var isShown = false;
      int? last;
      for (final (:amount, :balance) in rows) {
        if (amount == null || balance == null) return false;
        if (last != null && last + amount != balance) return false;

        isShown |= last != null && amount != 0;
        last = balance;
      }

      return isShown;
    }

    return follow(rows)
        ? BalanceLine.last
        : follow(rows.reversed)
        ? BalanceLine.first
        : null;
  }

  /// The Cyrillic letters come one after another, the marked ones of a language
  /// with Latin letters stand alone.
  static (TextEncoding, String?) _decode(Uint8List bytes) {
    for (final encoding in TextEncoding.values) {
      final text = decodeTable(bytes, encoding);
      if (text == null) continue;
      if (encoding == TextEncoding.windows1250 && _hasRuns(bytes)) continue;

      return (encoding, text);
    }

    return (TextEncoding.utf8, null);
  }

  static bool _hasRuns(Uint8List bytes) {
    var high = 0;
    var next = 0;
    for (var i = 1; i < bytes.length; i++) {
      if (bytes[i] < 0xC0) continue;

      high++;
      if (bytes[i - 1] >= 0xC0) next++;
    }

    return next * 2 > high;
  }

  static List<StatementRow> _tableRows(String text, String separator) {
    int cellsOf(String line) =>
        tableRows(line, separator).firstOrNull?.cells.length ?? 0;

    return tableRows(
      text,
      separator,
      isOneRow: (row) =>
          !linesOf(row)
              .skip(1)
              .any((line) => cellsOf(line) >= row.cells.length),
    ).take(maxImportLines + maxRowsToHeader).toList();
  }

  static bool _isHeader(StatementRow row) =>
      row.text.length <= maxStatementLineLength &&
      row.cells.where(_letters.hasMatch).length > 1 &&
      !row.cells
          .map(oneLine)
          .any(
            (cell) =>
                _onlyNumber.hasMatch(cell) ||
                _isLikeNumber(cell) ||
                _amountInside.hasMatch(cell) ||
                _dateInside.hasMatch(cell),
          );

  static List<String> _headersIn(List<StatementRow> rows) => [
    for (final row in rows.take(maxRowsToHeader))
      if (_isHeader(row)) row.text,
  ].take(_maxHeaders).toList();

  static int _usualCells(List<StatementRow> rows) =>
      _mostOf([for (final row in rows) row.cells.length]);

  /// The number that is there most often, the smallest of them.
  static int _mostOf(List<int> numbers) {
    final counts = <int, int>{};
    for (final number in numbers) {
      counts[number] = (counts[number] ?? 0) + 1;
    }

    return counts.entries.fold((key: 0, value: 0), (best, entry) {
      final MapEntry(:key, :value) = entry;

      return value > best.value || value == best.value && key < best.key
          ? (key: key, value: value)
          : best;
    }).key;
  }

  /// Up to the last column that is filled in most rows, the smaller one when
  /// there are as many of both: a longer row can have moved cells.
  static int _widthOf(List<StatementRow> rows) =>
      _mostOf([for (final row in rows) filledWidth(row.cells)])
          .clamp(1, maxStatementColumns);

  static int _fullWidthOf(List<StatementRow> rows) => rows
      .map((row) => filledWidth(row.cells))
      .fold(1, max)
      .clamp(1, maxStatementColumns);

  /// Under a [header] a column can be empty in most rows.
  static int _widthIn(List<StatementRow> rows, StatementRow header) =>
      max(_widthOf(rows), min(filledWidth(header.cells), maxStatementColumns));

  /// Of a table without a header. Only the file tells it: one column too many
  /// lets the cells of a row move without a word. More than in most rows there
  /// are only when the user has chosen such a column.
  static int _countOf(StatementFields fields, List<StatementRow> rows) {
    final used = [
      for (final MapEntry(:key, :value) in fields.entries)
        if (_columnFields.contains(key))
          if (value is List<Object?>)
            ...value.cast<int>()
          else if (value is int)
            value,
    ].fold(1, max);

    return max(_widthOf(rows), min(used, _fullWidthOf(rows)));
  }

  static const _columnFields = {
    'date',
    'description',
    'amount',
    'expense',
    'income',
    'currency',
    'bankId',
    'balance',
  };

  static List<StatementColumn> _columnsOf(
    List<StatementRow> rows,
    StatementRow? header,
  ) {
    final width = header == null ? _fullWidthOf(rows) : _widthIn(rows, header);
    String cell(StatementRow row, int i) =>
        i < row.cells.length ? cutText(oneLine(row.cells[i]), 60) : '';

    return [
      for (var i = 0; i < width; i++)
        (
          name: header == null ? '' : cell(header, i),
          samples: rows
              .map((row) => cell(row, i))
              .where((text) => text.isNotEmpty)
              .toSet()
              .take(_maxSamples)
              .toList(),
        ),
    ];
  }
}

/// The column with the days.
class _Days {
  _Days(this.column, this.format, this._dates);

  final int column;

  /// Null when two formats read all of them: 01/02 is the 1st or the 2nd.
  final String? format;
  final StatementDates _dates;

  /// An amount such as 5.12 is one too, when the days have no year.
  bool isDay(String text) => _formats.any((dates) => dates.read(text) != null);

  late final _formats = [
    for (final format in statementDateFormats)
      if (format != 'dd.MM' || this.format == 'dd.MM')
        StatementDates(format, _lastDay),
  ];

  bool reads(String text) => _dates.read(text) != null;

  bool isIn(List<String> cells) =>
      column <= cells.length && _dates.read(cells[column - 1]) != null;

  /// Null when no cell has a day.
  static _Days? find(List<List<String>> rows) {
    final width = rows.fold(0, (width, cells) => max(width, cells.length));
    final counts = <(int column, String format), int>{};

    for (final format in statementDateFormats) {
      final dates = StatementDates(format, _lastDay);
      for (final cells in rows) {
        for (final (i, cell) in cells.indexed) {
          if (dates.read(cell) == null) continue;

          counts[(i + 1, format)] = (counts[(i + 1, format)] ?? 0) + 1;
        }
      }
    }
    // An amount such as 5.12 is a day without a year.
    if (counts.keys.any((key) => key.$2 != 'dd.MM')) {
      counts.removeWhere((key, _) => key.$2 == 'dd.MM');
    }
    if (counts.isEmpty) return null;

    final most = counts.values.reduce(max);
    for (var column = 1; column <= width; column++) {
      final formats = [
        for (final format in statementDateFormats)
          if (counts[(column, format)] == most) format,
      ];
      if (formats.isEmpty) continue;

      return _Days(
        column,
        formats.length == 1 ? formats.single : null,
        StatementDates(formats.first, _lastDay),
      );
    }

    return null;
  }
}

/// Only whether a text is a day matters, not which year it is of.
final _lastDay = LocalDate(9999, 12, 31);
final _letters = RegExp(r'\p{L}', unicode: true);
final _amountInside = RegExp(r'\d[.,]\d{1,2}(?!\d)');
final _dateInside = RegExp(r'\d{1,4}[./-]\d{1,2}[./-]\d{1,4}');
final _onlyNumber = RegExp(r'^[+\-−–]?[\d.,/  -]+$');
final _numberStart = RegExp(r'^[+\-−–]? ?([^\d\s+\-−–]*) ?[+\-−–]? ?\d');

/// `23 kr.`, `Fr. 23.-`. A number of a document is not one: `REF123456`.
final _markedNumber = RegExp(
  r"^[+\-−–]? ?(?:[\d.,'’ ]*\d[^\d:]{1,5}|"
  r"\p{L}{1,3}\.? ?[+\-−–]?[\d.,'’ ]*\d[.,](?:\d{1,2}|[\-–])[^\d:]{0,5})$",
  unicode: true,
);
final _time = RegExp(r'^\d{1,2}:\d{2}');
final _fraction = RegExp(r'([.,])\d{2}(?!\d|[.,])');

final _dateName = _name('дата|date');

/// Not the day of the purchase.
final _bookedName = _name(
  'проводки|обработки|валютирования|'
  'value|posting|posted|booking|booked|processing|processed',
);
final _descriptionName = _name(
  'описание|назначение|детали|контрагент|получатель|'
  'description|details|merchant|payee|narrative',
);
final _amountName = _name('сумма|amount');
final _kindName = _name('тип|вид|type|kind|direction');
final _feeName = _name(
  'комиссия|комиссии|налог|налога|кэшбэк|кэшбэка|бонус|бонусов|'
  r'fees?|commission|tax|cashback|bonus',
);

/// Numbers with a fraction that are no amounts of a transaction.
final _rateName = _name('курс|лимит|rate|limit');
final _expenseName = _name(
  'дебет|расход|расходы|списание|списания|списано|'
  r'debits?|withdrawals?|expenses?|(?:paid|money) out',
);
final _incomeName = _name(
  'кредит|приход|поступление|поступления|зачисление|зачисления|зачислено|'
  r'credits?|deposits?|income|(?:paid|money) in',
);
final _balanceName = _name('остаток|баланс|сальдо|balance');

/// One of the [words], not a part of another one.
RegExp _name(String words) => RegExp(
  '(?:^|\\P{L})(?:$words)(?!\\p{L})',
  caseSensitive: false,
  unicode: true,
);
