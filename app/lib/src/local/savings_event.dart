import 'package:vektor_core/vektor_core.dart';

/// A row of `savings_events` in the replica: what has changed a goal or the
/// cushion besides the transfers to it.
typedef SavingsEvent = ({
  SavingsTarget target,

  /// It was there when the goal or the cushion was added.
  bool isOpening,

  /// With its sign, in minor units of the primary currency.
  int amount,
  DateTime at,
});

/// Throws an [Exception] if the row cannot be read.
SavingsEvent readSavingsEvent(Map<String, Object?> json) => switch (json) {
  {
    'target': final target,
    'kind': final String kind,
    'amount': final int amount,
    'at': final String at,
  } =>
    (
      target: SavingsTarget.fromJson(target),
      isOpening: kind == 'opening',
      amount: amount,
      at: DateTime.parse(at),
    ),
  _ => throw const FormatException('Not a savings event'),
};
