import 'dart:math';
import 'dart:typed_data';

import 'package:vektor_core/vektor_core.dart';

import '../import/container_unpacker.dart';
import '../import/pdf_reader.dart';
import '../import/unpack_task.dart';
import 'amount_text.dart';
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
    if (fields['header'] == null && fields['fileName'] == null) 'header',
  },
};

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

StatementFileType _typeOf(UnpackedFile file) => switch (file) {
  PlainFile() => StatementFileType.csv,
  PdfFile() => StatementFileType.pdf,
};

/// What the file is like: its columns, and the rows with a day in them.
class _Layout {
  const _Layout(
    this.fields,
    this.columns, {
    this.headers = const [],
    this._dated = 0,
    this._file,
    this._place,
  });

  final StatementFields fields;
  final List<StatementColumn> columns;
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
    final header = days == null
        ? null
        : rows
              .take(min(first, maxRowsToHeader))
              .where(_isHeader)
              // Above the table there are the name and the account.
              .where((row) => row.cells.length + 1 >= _widthOf(dated))
              .lastOrNull;

    return _Layout(
      {
        'kind': 'statement',
        'fileType': StatementFileType.csv.name,
        'header': ?header?.text,
        'encoding': encoding.name,
        'separator': best.separator.name,
        if (header == null) 'columnCount': _widthOf(dated),
        if (days != null) ..._found(dated, days, currency, header: header),
      },
      _columnsOf(dated, header),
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
  /// left to the user: a wrong one reads other amounts without a word.
  static StatementFields _found(
    List<StatementRow> rows,
    _Days days,
    Currency currency, {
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
    final amounts = <({int column, Map<int, BalanceLine> balances})>[
      for (final column in numbers)
        if (column <= usual &&
            texts(column).every((text) => moneyOf(text) != null) &&
            texts(column).any(_fraction.hasMatch) &&
            texts(column).any((text) => moneyOf(text)!.isNegative))
          (
            column: column,
            balances: {
              for (final other in numbers)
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
    ].where((found) => found.balances.length == numbers.length - 1).toList();
    final amount = amounts.length == 1 ? amounts.single : null;
    final codes = [
      for (final column in rest)
        if (texts(column).every((text) => currenciesOf(text).isNotEmpty))
          column,
    ];
    final words = [
      for (final column in rest)
        if (!codes.contains(column) &&
            !numbers.contains(column) &&
            texts(column).any(_letters.hasMatch))
          column,
    ];

    return {
      'decimal': ?decimal?.name,
      'dateFormat': ?days.format,
      if (isDayClear) 'date': days.column,
      if (words.length == 1 && words.single <= usual) 'description': words,
      if (amount != null) ...{
        'amount': amount.column,
        'sign': AmountSign.minusIsExpense.name,
      },
      if (codes.length == 1 && codes.single <= usual) 'currency': codes.single,
      if (amount?.balances.entries.singleOrNull
          case MapEntry(:final key, :final value)?) ...{
        'balance': key,
        'balanceLine': value.name,
      },
    };
  }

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
  static BalanceLine? _balanceLine(List<({int? amount, int? balance})> rows) {
    bool follow(Iterable<({int? amount, int? balance})> rows) {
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
      !row.cells.any((cell) => _onlyNumber.hasMatch(oneLine(cell)));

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
final _onlyNumber = RegExp(r'^[+\-−–]?[\d.,/  -]+$');
final _fraction = RegExp(r'([.,])\d{2}(?!\d|[.,])');
