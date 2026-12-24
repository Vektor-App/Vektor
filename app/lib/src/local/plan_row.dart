import 'package:vektor_core/vektor_core.dart';

/// A row of `plan_versions` in the replica.
typedef PlanRow = ({String itemId, int seq, PlanVersion version});

/// Throws an [Exception] if the row cannot be read.
PlanRow readPlanVersion(Map<String, Object?> json) => switch (json) {
  {
    'id': final String id,
    'item_id': final String itemId,
    'seq': final int seq,
    'kind': final String kind,
    'effective_from': final String effectiveFrom,
    'data': final data,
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
    ),
  _ => throw const FormatException('Not a plan version'),
};

/// The items of the [rows], by their ids.
List<PlanItem> planItemsOf(List<PlanRow> rows) {
  final sorted = [...rows]..sort((a, b) => a.seq.compareTo(b.seq));
  final ids = {for (final row in rows) row.itemId}.toList()..sort();

  return [
    for (final id in ids)
      PlanItem(
        id: id,
        versions: [
          for (final (:itemId, seq: _, :version) in sorted)
            if (itemId == id) version,
        ],
      ),
  ];
}
