import 'package:vektor_core/vektor_core.dart';

/// A row of `plan_versions` in the replica.
typedef PlanRow = ({
  String itemId,
  int seq,
  PlanVersion version,

  /// Instead of what this version is. Null when there was nothing.
  PlanItemData? was,

  /// Only of a goal and of the cushion.
  GoalDates? goalDates,
  String? reason,
  DateTime madeAt,
});

/// Throws an [Exception] if the row cannot be read.
PlanRow readPlanVersion(Map<String, Object?> json) => switch (json) {
  {
    'id': final String id,
    'item_id': final String itemId,
    'seq': final int seq,
    'kind': final String kind,
    'effective_from': final String effectiveFrom,
    'data': final data,
    'was': final was,
    'goal_dates': final goalDates,
    'reason': final String? reason,
    'created_at': final String madeAt,
  }
      when PlanVersionKind.values.any((value) => value.name == kind) =>
    (
      itemId: itemId,
      seq: seq,
      version: PlanVersion(
        id: id,
        kind: PlanVersionKind.values.byName(kind),
        effectiveFrom: LocalDate.parse(effectiveFrom),
        data: data == null ? null : PlanItemData.fromJson(data),
      ),
      was: was == null ? null : PlanItemData.fromJson(was),
      goalDates: goalDates == null ? null : GoalDates.fromJson(goalDates),
      reason: reason,
      madeAt: DateTime.parse(madeAt),
    ),
  _ => throw const FormatException('Not a plan version'),
};

/// The id of an archived row of `plan_items` and when it was archived. Throws a
/// [FormatException] for any other one.
MapEntry<String, DateTime> readArchivedItem(Map<String, Object?> json) =>
    switch (json) {
      {
        'id': final String id,
        'status': 'archived',
        'archived_at': final String at,
      } =>
        MapEntry(id, DateTime.parse(at)),
      _ => throw const FormatException('Not an archived item'),
    };

/// The items of the [rows], by their ids. [archived]: the ids of those in the
/// archive.
List<PlanItem> planItemsOf(
  List<PlanRow> rows, {
  Iterable<String> archived = const [],
}) {
  final sorted = [...rows]..sort(_bySeq);
  final ids = {for (final row in rows) row.itemId}.toList()..sort();

  return [
    for (final id in ids)
      PlanItem(
        id: id,
        isArchived: archived.contains(id),
        versions: [
          for (final row in sorted)
            if (row.itemId == id) row.version,
        ],
      ),
  ];
}

/// The last one first.
List<PlanRow> planHistoryOf(List<PlanRow> rows) => [...rows]
  ..sort(
    (a, b) => switch (b.madeAt.compareTo(a.madeAt)) {
      0 => _bySeq(b, a),
      final byTime => byTime,
    },
  );

int _bySeq(PlanRow a, PlanRow b) => a.seq.compareTo(b.seq);
