import '../time/local_date.dart';
import 'plan_item_data.dart';

/// An item of the plan with all its versions. The server and the app read them
/// by the same rules (UC-10).
class PlanItem {
  PlanItem({
    required String id,
    bool isArchived = false,
    required List<PlanVersion> versions,
  }) : this._(id, isArchived, _withoutUndone(versions));

  PlanItem._(this.id, this.isArchived, this.made) : versions = _inForce(made);

  final String id;
  final bool isArchived;

  /// Those that are not undone, in the order in which they were made. Empty when
  /// the creation of the item is undone.
  final List<PlanVersion> made;

  /// Those that are ever in force, by their dates. A deletion is the last one.
  final List<PlanVersion> versions;

  /// The content in force on [date]. Null before the first version and after a
  /// deletion.
  PlanItemData? at(LocalDate date) => versions
      .where((version) => version.effectiveFrom.compareTo(date) <= 0)
      .lastOrNull
      ?.data;

  /// The first day without the item. Null if it is not deleted.
  LocalDate? get deletedFrom => switch (versions.lastOrNull) {
    PlanVersion(kind: PlanVersionKind.deleted, :final effectiveFrom) =>
      effectiveFrom,
    _ => null,
  };

  /// The content in force on [date] and all that is planned for later. Empty for
  /// an archived item and for one that is deleted on [date].
  List<PlanItemData> contentFrom(LocalDate date) => [
    if (!isArchived) ...[
      ?at(date),
      for (final version in versions)
        if (version.effectiveFrom.compareTo(date) > 0) ?version.data,
    ],
  ];

  /// Of versions with one date the last made counts. A deletion is final:
  /// nothing planned after its date brings the item back.
  static List<PlanVersion> _inForce(List<PlanVersion> made) {
    final byDate = <LocalDate, PlanVersion>{};

    for (final version in made) {
      final date = version.effectiveFrom;
      if (byDate[date]?.kind != PlanVersionKind.deleted) byDate[date] = version;
    }

    final sorted = [
      for (final date in byDate.keys.toList()..sort()) byDate[date]!,
    ];
    final deletion = sorted.indexWhere(
      (version) => version.kind == PlanVersionKind.deleted,
    );

    return deletion < 0 ? sorted : sorted.sublist(0, deletion + 1);
  }

  static List<PlanVersion> _withoutUndone(List<PlanVersion> versions) {
    final left = <PlanVersion>[];

    for (final version in versions) {
      if (version.kind != PlanVersionKind.undo) {
        left.add(version);
      } else if (left.isNotEmpty) {
        left.removeLast();
      }
    }

    return left;
  }
}

enum PlanVersionKind { added, changed, deleted, undo }

/// The versions of an item are in the order in which they were made.
class PlanVersion {
  PlanVersion({
    required this.id,
    required this.kind,
    required this.effectiveFrom,
    this.isFixed = false,
    PlanItemData? data,
  }) : data = kind == PlanVersionKind.deleted ? null : data;

  final String id;
  final PlanVersionKind kind;
  final LocalDate effectiveFrom;

  /// Made before the open period: it cannot be undone any more (UC-10).
  final bool isFixed;

  /// Null for a deletion.
  final PlanItemData? data;
}
