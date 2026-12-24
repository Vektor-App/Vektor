import '../json_reader.dart';

enum PriorityKind { payments, everyday, events, line, cushion, goal }

/// A line in the order of priorities (UC-6.6).
class PriorityRef {
  const PriorityRef._(this.kind) : itemId = null;

  const PriorityRef.goal(String this.itemId) : kind = PriorityKind.goal;

  factory PriorityRef.fromJson(
    Object? json, [
    JsonPlace at = const JsonPlace('priority'),
  ]) => readObject(
    json,
    at,
    (fields) =>
        switch (fields.required('type', readEnum(PriorityKind.values))) {
          PriorityKind.goal => PriorityRef.goal(
            fields.required('itemId', readUuid),
          ),
          final kind => PriorityRef._(kind),
        },
  );

  static const payments = PriorityRef._(PriorityKind.payments);
  static const everyday = PriorityRef._(PriorityKind.everyday);
  static const events = PriorityRef._(PriorityKind.events);
  static const line = PriorityRef._(PriorityKind.line);
  static const cushion = PriorityRef._(PriorityKind.cushion);

  final PriorityKind kind;

  /// Set only for a goal.
  final String? itemId;

  Map<String, Object?> toJson() => {'type': kind.name, 'itemId': ?itemId};

  @override
  bool operator ==(Object other) =>
      other is PriorityRef && other.kind == kind && other.itemId == itemId;

  @override
  int get hashCode => Object.hash(kind, itemId);
}
