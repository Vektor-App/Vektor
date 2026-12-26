import 'package:vektor_core/vektor_core.dart';

import '../import/pdf_reader.dart';
import 'amount_text.dart';
import 'bank_text.dart';
import 'table_rows.dart';

/// A text in one line, with single spaces.
String oneLine(String text) =>
    plainBankText(text).replaceAll(_spaces, ' ').trim();

/// Not longer than [maxLength], and without a half of a character.
String cutText(String text, int maxLength) {
  if (text.length <= maxLength) return text;

  final last = text.codeUnitAt(maxLength - 1);

  return text
      .substring(0, last & 0xFC00 == 0xD800 ? maxLength - 1 : maxLength)
      .trim();
}

/// An amount with the [decimal] sign that the template says, so `1,684` is
/// clear. Null when it is not one number. `isOther`: it has a currency, and not
/// this one.
({Money? money, bool isOther}) statementAmount(
  String text,
  Currency currency,
  DecimalSign decimal,
) {
  var rest = oneLine(text);
  var sign = '';

  void takeSign() {
    if (sign.isNotEmpty) return;

    sign = _sign.firstMatch(rest)?[0] ?? '';
    rest = rest.substring(sign.length).trim();
  }

  takeSign();

  for (final pattern in [currencyAtStart, currencyAtEnd]) {
    final name = pattern.firstMatch(rest);
    if (name == null) continue;
    if (!currenciesOf(name[1]!).contains(currency.code)) {
      return (money: null, isOther: true);
    }

    rest = rest.replaceRange(name.start, name.end, '').trim();
    takeSign();
  }

  final point = decimal == DecimalSign.comma ? ',' : '.';
  final parts = rest.split(point);
  if (parts.length > 2) return (money: null, isOther: false);

  // `23.-` is 23.00.
  if (parts.length == 2 && _dash.hasMatch(parts.last)) parts.last = '0';

  final whole = parts.first;
  if (parts.length == 2 && !_digits.hasMatch(parts.last) ||
      !(decimal == DecimalSign.comma ? _groupsByPoint : _groupsByComma)
          .hasMatch(whole)) {
    return (money: null, isOther: false);
  }

  // More digits than the currency has mean something only as zeros.
  var fraction = parts.length == 2 ? parts.last : '';
  while (fraction.length > currency.minorDigits && fraction.endsWith('0')) {
    fraction = fraction.substring(0, fraction.length - 1);
  }
  if (fraction.length > currency.minorDigits) {
    return (money: null, isOther: false);
  }

  fraction = fraction.padRight(currency.minorDigits, '0');
  final number = whole.replaceAll(_groupSign, '');

  return (
    money: parseAmountText(
      fraction.isEmpty ? '$sign$number' : '$sign$number.$fraction',
      currency,
    ),
    isOther: false,
  );
}

/// Reads the dates of one format. What comes after a date in its cell, such as
/// a time, does not matter.
class StatementDates {
  StatementDates(this._format, this._today);

  final String _format;
  final LocalDate _today;

  bool get _hasYear => _format.contains('y');

  late final _pattern = _format.replaceAllMapped(
    RegExp('d+|M+|y+|[^dMy]'),
    (part) => switch (part[0]!) {
      'dd' => r'(?<day>\d{1,2})',
      'MM' => r'(?<month>\d{1,2})',
      'yyyy' => r'(?<year>\d{4})',
      'yy' => r'(?<year>\d{2})',
      final sign => RegExp.escape(sign),
    },
  );
  late final _atStart = RegExp('^$_pattern(?![^ T,;])');
  late final _inside = RegExp('(?<![\\d.,/-])$_pattern(?![\\d/-]|[.,]\\d)');

  LocalDate? read(String text) => _read(_atStart.firstMatch(oneLine(text)));

  /// The first one in [text], and the text without it. Without a year a part of
  /// an amount looks the same, so then there is none.
  (LocalDate?, String) take(String text) {
    final match = _hasYear ? _inside.firstMatch(text) : null;

    return match == null
        ? (null, text)
        : (_read(match), text.replaceRange(match.start, match.end, ' '));
  }

  LocalDate? _read(RegExpMatch? match) {
    if (match == null) return null;

    int part(String name) => int.parse(match.namedGroup(name)!);
    final day = part('day');
    final month = part('month');
    if (_hasYear) {
      final year = part('year');

      return _dateOf(year < 100 ? 2000 + year : year, month, day);
    }

    final date = _dateOf(_today.year, month, day);

    return date != null && date.compareTo(_today) <= 0
        ? date
        : _dateOf(_today.year - 1, month, day);
  }

  static LocalDate? _dateOf(int year, int month, int day) {
    try {
      return LocalDate(year, month, day);
    } on FormatException {
      return null;
    }
  }
}

/// The rows of a table. One with line breaks has as many cells as the table,
/// which is [width], and no line of it is a row of its own.
Iterable<StatementRow> statementRows(
  StatementTemplate template,
  String text, {
  required int width,
}) {
  final separator = template.separator!.character;
  // Only whether it is a date.
  final dates = StatementDates(template.dateFormat, LocalDate(9999, 12, 31));

  bool isRow(String line, int count) {
    final cells = tableRows(line, separator).firstOrNull?.cells ?? const [];

    return cells.length >= count ||
        filledWidth(cells) >= width ||
        cells.length >= template.date &&
            dates.read(cells[template.date - 1]) != null;
  }

  return tableRows(
    text,
    separator,
    isOneRow: (row) =>
        row.cells.length >= width &&
        filledWidth(row.cells) <= width &&
        !linesOf(row).skip(1).any((line) => isRow(line, row.cells.length)),
  );
}

/// How many columns a table has: those with a name in the header, else what the
/// template says.
int tableWidth(StatementTemplate template) => switch (template.header) {
  final header? => filledWidth(
    tableRows(header, template.separator!.character).firstOrNull?.cells ??
        const [],
  ),
  null => template.columnCount!,
};

/// Without the empty cells at the end.
int filledWidth(List<String> cells) =>
    cells.lastIndexWhere((cell) => oneLine(cell).isNotEmpty) + 1;

/// A row of a page, and where it is.
typedef PageRow = ({StatementRow row, int page, double top, double bottom});

/// The rows of the [pages] with the cells between the [columnStarts]. What is
/// left of the first one is in no cell.
Iterable<PageRow> pageRows(List<PdfPage> pages, List<int> columnStarts) sync* {
  var lineNo = 0;

  for (final (page, PdfPage(:runs)) in pages.indexed) {
    final rows = <List<PdfTextRun>>[];

    for (final run in [
      ...runs,
    ]..sort((a, b) => _middle(a).compareTo(_middle(b)))) {
      final isSame = rows.isNotEmpty && _middle(run) < rows.last.first.bottom;
      if (isSame) {
        rows.last.add(run);
      } else {
        rows.add([run]);
      }
    }

    for (final row in rows) {
      row.sort((a, b) => a.left.compareTo(b.left));
      final cells = [
        for (final (i, start) in columnStarts.indexed)
          [
            for (final run in row)
              if ((run.left + run.right) / 2 case final x
                  when x >= start &&
                      (i + 1 == columnStarts.length || x < columnStarts[i + 1]))
                run.text,
          ].join(' '),
      ];

      yield (
        row: StatementRow(
          ++lineNo,
          [for (final run in row) run.text].join(' '),
          cells,
        ),
        page: page,
        top: row.map((run) => run.top).reduce((a, b) => a < b ? a : b),
        bottom: row.map((run) => run.bottom).reduce((a, b) => a > b ? a : b),
      );
    }
  }
}

double _middle(PdfTextRun run) => (run.top + run.bottom) / 2;

final _spaces = RegExp(r'\s+');
final _sign = RegExp('^[+\\-−–]');
final _digits = RegExp(r'^\d+$');
final _dash = RegExp('^ ?[\\-−–—]\$');
final _groupSign = RegExp("[.,'’ ]");
final _groupsByPoint = _groupsWith('.');
final _groupsByComma = _groupsWith(',');

/// The same sign, or none, between all groups of three.
RegExp _groupsWith(String sign) =>
    RegExp("^(?:\\d+|\\d{1,3}([$sign'’ ])\\d{3}(?:\\1\\d{3})*)\$");
