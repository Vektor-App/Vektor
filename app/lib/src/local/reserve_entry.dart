enum ReserveEntryKind { replenish, consume, correction }

/// A row of `reserve_entries` in the replica: what came to the contingency
/// reserve or went out of it. In minor units of the primary currency.
typedef ReserveEntry = ({
  String id,
  ReserveEntryKind kind,

  /// With its sign.
  int amount,
  int was,
  int became,
  String? periodId,
  DateTime at,
});

/// Throws an [Exception] if the row cannot be read.
ReserveEntry readReserveEntry(Map<String, Object?> json) => switch (json) {
  {
    'id': final String id,
    'kind': final String kind,
    'amount': final int amount,
    'was': final int was,
    'became': final int became,
    'period_id': final String? periodId,
    'at': final String at,
  }
      when ReserveEntryKind.values.any((value) => value.name == kind) =>
    (
      id: id,
      kind: ReserveEntryKind.values.byName(kind),
      amount: amount,
      was: was,
      became: became,
      periodId: periodId,
      at: DateTime.parse(at),
    ),
  _ => throw const FormatException('Not a reserve entry'),
};
