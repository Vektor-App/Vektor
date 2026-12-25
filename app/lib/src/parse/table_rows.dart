import 'dart:convert';
import 'dart:typed_data';

import 'package:vektor_core/vektor_core.dart';

import 'bank_text.dart';

/// A row of a table or of a page.
class StatementRow {
  const StatementRow(this.lineNo, this.text, this.cells);

  /// Of its first line in the file, from 1.
  final int lineNo;

  /// As it is in the file.
  final String text;
  final List<String> cells;
}

/// Null when [bytes] are not a text in the [encoding].
String? decodeTable(Uint8List bytes, TextEncoding encoding) {
  final high = switch (encoding) {
    TextEncoding.utf8 => null,
    TextEncoding.windows1250 => _windows1250,
    TextEncoding.windows1251 => _windows1251,
  };

  if (high == null) {
    try {
      return utf8.decode(bytes);
    } on FormatException {
      return null;
    }
  }

  final codes = Uint16List(bytes.length);
  for (final (i, byte) in bytes.indexed) {
    final code = byte < 0x80 ? byte : high.codeUnitAt(byte - 0x80);
    if (code == _undefined) return null;

    codes[i] = code;
  }

  return String.fromCharCodes(codes);
}

/// The rows of a table that are not empty. A cell in quotes can have the
/// [separator], doubled quotes and line breaks in it. A quote that nobody has
/// closed would take the rows below along, so [isOneRow] says whether a row with
/// line breaks is one; else its quotes hold no line breaks.
Iterable<StatementRow> tableRows(
  String text,
  String separator, {
  bool Function(StatementRow row)? isOneRow,
}) sync* {
  var lineNo = 1;
  var at = 0;

  while (at < text.length) {
    var (row, end) = _rowAt(text, at, separator, lineNo, hasBreaks: true);
    if (_lineBreak.hasMatch(row.text) && isOneRow != null && !isOneRow(row)) {
      (row, end) = _rowAt(text, at, separator, lineNo, hasBreaks: false);
    }

    if (row.cells.any((cell) => plainBankText(cell).trim().isNotEmpty)) {
      yield row;
    }

    lineNo += _lineBreak.allMatches(row.text).length + 1;
    at = end;
    if (at < text.length) at += text.startsWith('\r\n', at) ? 2 : 1;
  }
}

/// The lines of the file that the [row] is on.
List<String> linesOf(StatementRow row) => row.text.split(_lineBreak);

(StatementRow, int) _rowAt(
  String text,
  int start,
  String separator,
  int lineNo, {
  required bool hasBreaks,
}) {
  final cells = <String>[];
  var at = start;

  while (true) {
    final (cell, end) =
        _quotedCell(text, at, separator, hasBreaks: hasBreaks) ??
        _plainCell(text, at, separator);
    cells.add(cell);
    at = end;

    if (at >= text.length || text[at] != separator) break;
    at++;
  }

  return (StatementRow(lineNo, text.substring(start, at), cells), at);
}

(String, int) _plainCell(String text, int start, String separator) {
  var end = start;
  while (end < text.length &&
      text[end] != separator &&
      text[end] != '\n' &&
      text[end] != '\r') {
    end++;
  }

  return (text.substring(start, end), end);
}

/// Null when the quote does not end at the end of the cell: then it is a part of
/// a text such as `"Shop" Ltd`, and must not swallow the rows below.
(String, int)? _quotedCell(
  String text,
  int start,
  String separator, {
  required bool hasBreaks,
}) {
  if (start >= text.length || text[start] != '"') return null;

  var end = text.indexOf('"', start + 1);
  while (end >= 0 && text.startsWith('""', end)) {
    end = text.indexOf('"', end + 2);
  }
  if (end < 0) return null;

  final next = end + 1;
  if (next < text.length &&
      text[next] != separator &&
      text[next] != '\n' &&
      text[next] != '\r') {
    return null;
  }

  final cell = text.substring(start + 1, end);
  if (!hasBreaks && _lineBreak.hasMatch(cell)) return null;

  return (cell.replaceAll('""', '"'), next);
}

final _lineBreak = RegExp(r'\r\n|\r|\n');
const _undefined = 0xFFFD;

/// The characters from 0x80.
const _windows1250 =
    '€\uFFFD\u201A\uFFFD\u201E\u2026\u2020\u2021\uFFFD\u2030Š\u2039ŚŤŽŹ\uFFFD\u2018\u2019\u201C\u201D\u2022\u2013\u2014\uFFFD\u2122š\u203Aśťžź'
    '\u00A0ˇ\u02D8Ł\u00A4Ą\u00A6\u00A7\u00A8\u00A9Ş\u00AB\u00AC\u00AD\u00AEŻ\u00B0\u00B1\u02DBł\u00B4µ\u00B6\u00B7\u00B8ąş\u00BBĽ\u02DDľż'
    'ŔÁÂĂÄĹĆÇČÉĘËĚÍÎĎĐŃŇÓÔŐÖ\u00D7ŘŮÚŰÜÝŢß'
    'ŕáâăäĺćçčéęëěíîďđńňóôőö\u00F7řůúűüýţ\u02D9';
const _windows1251 =
    'ЂЃ\u201Aѓ\u201E\u2026\u2020\u2021€\u2030Љ\u2039ЊЌЋЏђ\u2018\u2019\u201C\u201D\u2022\u2013\u2014\uFFFD\u2122љ\u203Aњќћџ'
    '\u00A0ЎўЈ\u00A4Ґ\u00A6\u00A7Ё\u00A9Є\u00AB\u00AC\u00AD\u00AEЇ\u00B0\u00B1Ііґµ\u00B6\u00B7ё\u2116є\u00BBјЅѕї'
    'АБВГДЕЖЗИЙКЛМНОПРСТУФХЦЧШЩЪЫЬЭЮЯ'
    'абвгдежзийклмнопрстуфхцчшщъыьэюя';
