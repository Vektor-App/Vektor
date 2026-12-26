import 'local_date.dart';

/// The moment for which a balance snapshot is valid (spec "Account balance").
/// When two are equal, the later recorded snapshot wins.
class SnapshotMoment implements Comparable<SnapshotMoment> {
  SnapshotMoment(DateTime at, this.rank, {this.date})
    : assert(rank == 0 || rank == 1),
      at = at.toUtc();

  final DateTime at;

  /// 0 — the end of a statement day, [at] is the start of the next day;
  /// 1 — an exact moment.
  final int rank;

  /// The day of the statement. [at] can be on another one after the user has
  /// changed the time zone.
  final LocalDate? date;

  @override
  int compareTo(SnapshotMoment other) {
    final byMoment = at.compareTo(other.at);

    return byMoment != 0 ? byMoment : rank.compareTo(other.rank);
  }

  @override
  bool operator ==(Object other) =>
      other is SnapshotMoment && other.at == at && other.rank == rank;

  @override
  int get hashCode => Object.hash(at, rank);

  @override
  String toString() => '$at rank $rank';
}
