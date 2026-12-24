import '../json_reader.dart';

enum ChangeOp { upsert, delete }

/// The last change of one entity.
class Change {
  const Change({
    required this.entity,
    required this.id,
    required this.op,
    this.row,
  });

  factory Change.fromJson(Object? json, [JsonPlace at = const JsonPlace('')]) =>
      readObject(
        json,
        at,
        (fields) => Change(
          entity: fields.required('entity', readString),
          id: fields.required('id', readUuid),
          op: fields.required('op', readEnum(ChangeOp.values)),
          row: fields.optional(
            'row',
            (json, at) =>
                json is Map<String, Object?> ? json : throw at.invalid(),
          ),
        ),
      );

  /// The name of a server table. A newer server can send one that this version
  /// does not know.
  final String entity;
  final String id;
  final ChangeOp op;

  /// The replicated columns. Null for [ChangeOp.delete].
  final Map<String, Object?>? row;

  Map<String, Object?> toJson() => {
    'entity': entity,
    'id': id,
    'op': op.name,
    'row': ?row,
  };
}
