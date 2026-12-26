/// A row of `imports` in the replica: a statement that was imported (UC-16).
typedef ImportedFile = ({
  String id,
  String fileName,
  int lineCount,
  DateTime importedAt,
});

/// Throws an [Exception] if the row cannot be read.
ImportedFile readImportedFile(Map<String, Object?> json) => switch (json) {
  {
    'id': final String id,
    'file_name': final String fileName,
    'line_count': final int lineCount,
    'imported_at': final String importedAt,
  } =>
    (
      id: id,
      fileName: fileName,
      lineCount: lineCount,
      importedAt: DateTime.parse(importedAt),
    ),
  _ => throw const FormatException('Not an import'),
};
