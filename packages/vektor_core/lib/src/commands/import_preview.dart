import '../json_reader.dart';
import '../money/money.dart';

/// What an import does with a line.
enum ImportLineStatus {
  added('new'),
  known('known'),

  /// It may be the same as another transaction: the user decides.
  duplicate('duplicate'),

  /// The same, and the other one is a hold.
  hold('hold');

  const ImportLineStatus(this.code);

  final String code;
}

typedef ImportPreviewLine = ({
  int lineNo,
  ImportLineStatus status,

  /// Whether it waits in the "review" queue then, with its transfer if it is a
  /// side of one. False for a possible duplicate, which [status] tells.
  bool isForReview,
});

/// What an import would do (D-10).
class ImportPreview {
  const ImportPreview({
    required this.lines,
    required this.total,
    this.alreadyImportedAt,
  });

  factory ImportPreview.fromJson(
    Object? json, [
    JsonPlace at = const JsonPlace(''),
  ]) => readObject(
    json,
    at,
    (fields) => ImportPreview(
      lines: fields.required(
        'lines',
        readList(
          (json, at) => readObject(
            json,
            at,
            (line) => (
              lineNo: line.required('lineNo', readInt),
              status: line.required('status', _readStatus),
              isForReview: line.optional('isForReview', readBool) ?? false,
            ),
          ),
        ),
      ),
      total: fields.required('total', readTotal),
      alreadyImportedAt: fields.optional('alreadyImportedAt', readMoment),
    ),
  );

  /// In the order of the request.
  final List<ImportPreviewLine> lines;

  /// The sum of all lines, also of the known ones.
  final Money total;

  /// When this file was imported before. Then nothing of it is new.
  final DateTime? alreadyImportedAt;

  Map<String, Object?> toJson() => {
    'lines': [
      for (final (:lineNo, :status, :isForReview) in lines)
        {
          'lineNo': lineNo,
          'status': status.code,
          if (isForReview) 'isForReview': true,
        },
    ],
    'total': total.toJson(),
    'alreadyImportedAt': ?alreadyImportedAt?.toUtc().toIso8601String(),
  };
}

ImportLineStatus _readStatus(Object? json, JsonPlace at) =>
    ImportLineStatus.values
        .where((status) => status.code == json)
        .firstOrNull ??
    (throw at.invalid());
