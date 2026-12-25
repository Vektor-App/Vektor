import 'package:vektor_core/vektor_core.dart';

/// Another amount of a payout, in minor units.
typedef PayoutChange = ({DateTime at, int was, int became, String? reason});

/// A row of `payouts` in the replica: it has opened a period.
typedef ConfirmedPayout = ({
  String id,
  LocalDate expected,

  /// The first day of its period.
  LocalDate actual,

  /// In minor units of the primary currency. 0: there was no payout.
  int amount,

  /// The inflow, when it is recorded.
  String? transactionId,

  /// The command that has confirmed it, from any device. Null: not known.
  String? commandId,

  /// What was expected when the period before it opened. Null for the first one.
  Corridor? forecast,

  /// In the order in which they were made.
  List<PayoutChange> history,
});

/// Throws an [Exception] if the row cannot be read.
ConfirmedPayout readConfirmedPayout(Map<String, Object?> json) =>
    switch (json) {
      {
        'id': final String id,
        'expected_date': final String expected,
        'actual_date': final String actual,
        'amount': final int amount,
        'transaction_id': final String? transactionId,
        'forecast_at_prev_open': final forecast,
        'history': final List<Object?>? history,
      } =>
        (
          id: id,
          expected: LocalDate.parse(expected),
          actual: LocalDate.parse(actual),
          amount: amount,
          transactionId: transactionId,
          commandId: json['command_id'] as String?,
          forecast: forecast == null ? null : Corridor.fromJson(forecast),
          history: [
            for (final change in history ?? const <Object?>[])
              _readChange(change),
          ],
        ),
      _ => throw const FormatException('Not a payout'),
    };

PayoutChange _readChange(Object? json) => switch (json) {
  {
    'at': final String at,
    'was': {'minor': final int was},
    'became': {'minor': final int became},
  } =>
    (
      at: DateTime.parse(at),
      was: was,
      became: became,
      reason: json['reason'] as String?,
    ),
  _ => throw const FormatException('Not a change of a payout'),
};
