import 'package:vektor_core/vektor_core.dart';

/// A row of `deviations` in the replica: a change of one plan item in one period
/// only (UC-10.5).
typedef Deviation = ({
  String periodId,

  /// Of a payment or an event with its planned day.
  ItemRef item,
  DeviationChange change,
  String? reason,

  /// A cut of "no payout". It is taken back when the payout comes after all.
  bool isCut,
});

/// Throws an [Exception] if the row cannot be read.
Deviation readDeviation(Map<String, Object?> json) => switch (json) {
  {
    'period_id': final String periodId,
    'item_id': final String itemId,
    'occurrence': final String? occurrence,
    'change': final Object change,
    'reason': final String? reason,
  } =>
    (
      periodId: periodId,
      item: ItemRef(
        itemId,
        occurrence == null ? null : LocalDate.parse(occurrence),
      ),
      change: DeviationChange.fromJson(change),
      reason: reason,
      isCut: json['cut_from'] != null,
    ),
  _ => throw const FormatException('Not a deviation'),
};
