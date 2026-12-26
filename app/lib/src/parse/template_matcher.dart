import 'dart:typed_data';

import 'package:vektor_core/vektor_core.dart';

import '../import/container_unpacker.dart';
import '../import/pdf_reader.dart';
import '../import/unpack_task.dart';
import 'parse_runner.dart';
import 'statement_text.dart';
import 'table_rows.dart';

/// Finds the template of a statement (UC-16.3).
class TemplateMatcher {
  const TemplateMatcher(this._runner, {this._timeout = matchTimeout});

  final ParseRunner _runner;
  final Duration _timeout;

  static const matchTimeout = Duration(seconds: 30);

  /// The one of [templates] with all its features in the statement [unpacked]
  /// from the file [fileName]. Null when there is none, and also when there are
  /// several: then the user chooses. Throws [Unreadable] when it takes too long.
  Future<StatementTemplate?> pick(
    List<StatementTemplate> templates,
    Unpacked unpacked, {
    String? fileName,
  }) async {
    if (templates.isEmpty) return null;

    try {
      final found = await _runner.run(
        MatchTask(templates, unpacked.files, fileName),
        _timeout,
      );

      return found.length == 1 ? templates[found.single] : null;
    } on ParseTimeout {
      throw const Unreadable(UnreadableReason.timeout);
    } on ParseFailed {
      return null;
    }
  }
}

/// Gives the places of the templates that fit.
class MatchTask extends ParseTask<List<int>> {
  const MatchTask(this._templates, this._files, this._fileName);

  static const type = 'match';

  final List<StatementTemplate> _templates;
  final List<UnpackedFile> _files;
  final String? _fileName;

  @override
  Map<String, Object?> toJson() => {
    'type': type,
    'templates': [for (final template in _templates) template.toJson()],
    'unpacked': UnpackTask.writeFiles(_files),
    'fileName': _fileName,
  };

  @override
  List<Uint8List> get files => UnpackTask.bytesOf(_files);

  @override
  List<int> readResult(Object? json, List<Uint8List> files) =>
      (json! as List<Object?>).cast();

  static List<int> perform(Map<String, Object?> json, List<Uint8List> bytes) {
    final files = UnpackTask.readFiles(json['unpacked'], bytes);
    final fileName = json['fileName'] as String?;

    return [
      for (final (i, template) in (json['templates']! as List).indexed)
        if (Template.fromJson(template) case final StatementTemplate template
            when files.any(
              (file) =>
                  _hasName(template, [fileName, file.name]) &&
                  (template.header == null
                      ? isOfType(template, file)
                      : hasHeader(template, file)),
            ))
          i,
    ];
  }

  static bool _hasName(StatementTemplate template, List<String?> names) {
    final part = template.fileName?.toLowerCase();

    return part == null ||
        names.any((name) => name != null && name.toLowerCase().contains(part));
  }
}

/// A page without a text, such as the cover of an attachment, is no statement.
bool isOfType(StatementTemplate template, UnpackedFile file) => switch (file) {
  PlainFile() => template.fileType == StatementFileType.csv,
  PdfFile(:final pages) =>
    template.fileType == StatementFileType.pdf &&
        pages.any((page) => page.runs.isNotEmpty),
};

/// Whether the [file] is of the type of the [template] and has its header.
bool hasHeader(StatementTemplate template, UnpackedFile file) {
  final header = template.header;
  if (header == null || !isOfType(template, file)) return false;

  switch (file) {
    case PlainFile(:final bytes):
      final text = decodeTable(bytes, template.encoding!);
      if (text == null) return false;

      final separator = template.separator!.character;
      final isHeader = headerTest(header, separator);

      return statementRows(
        template,
        text,
        width: headerWidth(template),
      ).take(maxRowsToHeader).any(isHeader);
    case PdfFile(:final pages):
      return pageRows(
        pages.take(1).toList(),
        const [],
      ).any((row) => phrase(header).hasMatch(row.row.text));
  }
}

/// Banks write the name and the account above the header, not a whole page.
const maxRowsToHeader = 100;

/// All the names of the columns are the same: a bank that adds a column can move
/// the others, and then the amounts would be of another one.
bool Function(StatementRow row) headerTest(String header, String separator) {
  final names = _namesIn(
    tableRows(header, separator).firstOrNull?.cells ?? const [],
  );

  return (row) => _namesIn(row.cells) == names;
}

/// Without the empty cells at the end.
String _namesIn(List<String> cells) =>
    cells.map((cell) => oneLine(cell).toLowerCase()).join('\n').trimRight();

/// [text] in any case, with any spaces between its words.
RegExp phrase(String text) => RegExp(
  oneLine(text).split(' ').map(RegExp.escape).join(r'\s+'),
  caseSensitive: false,
  unicode: true,
);
