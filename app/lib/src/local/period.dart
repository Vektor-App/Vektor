import 'package:vektor_core/vektor_core.dart';

/// A row of `periods` in the replica.
typedef Period = ({
  String id,
  LocalDate start,

  /// The first day of the next one. Null for the open period.
  LocalDate? end,
  DateTime? closedAt,

  /// That opened it. Null for the initial period.
  String? payoutId,

  /// Its plan on its first day.
  List<PayoutDeduction> allocation,
});

/// Throws an [Exception] if the row cannot be read.
Period readPeriod(Map<String, Object?> json) => switch (json) {
  {
    'id': final String id,
    'start_date': final String start,
    'end_date': final String? end,
    'closed_at': final String? closedAt,
    'payout_id': final String? payoutId,
    'allocation': final List<Object?>? allocation,
  } =>
    (
      id: id,
      start: LocalDate.parse(start),
      end: end == null ? null : LocalDate.parse(end),
      closedAt: closedAt == null ? null : DateTime.parse(closedAt),
      payoutId: payoutId,
      allocation: [
        for (final group in allocation ?? const <Object?>[])
          PayoutDeduction.fromJson(group),
      ],
    ),
  _ => throw const FormatException('Not a period'),
};
