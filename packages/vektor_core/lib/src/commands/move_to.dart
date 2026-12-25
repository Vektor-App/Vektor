import '../json_reader.dart';

enum MoveToKind { goal, cushion, release }

/// Where the money of a goal goes when the goal ends (UC-25.2).
class MoveTo {
  const MoveTo(this.kind, {this.goalId});

  factory MoveTo.fromJson(Object? json, JsonPlace at) =>
      readObject(json, at, (fields) {
        final kind = fields.required('kind', readEnum(MoveToKind.values));
        final goalId = fields.optional('goalId', readUuid);

        if (goalId != null && kind != MoveToKind.goal) {
          throw fields.invalid('goalId');
        }

        return MoveTo(kind, goalId: goalId);
      });

  final MoveToKind kind;

  /// Only of [MoveToKind.goal], where the server requires it.
  final String? goalId;

  Map<String, Object?> toJson() => {'kind': kind.name, 'goalId': ?goalId};
}
