import 'package:vektor_core/vektor_core.dart';

/// What an exchange has given and brought, both without a sign. The rate is this
/// pair and nothing else.
typedef ExchangeAmounts = ({Money from, Money to});

/// What a correction made of the amounts.
typedef ExchangeChange = ({
  DateTime at,
  ExchangeAmounts was,
  ExchangeAmounts became,
});

/// Money of one currency for money of the other one (UC-21). A row of
/// `exchanges` in the replica.
class ExchangeRecord {
  const ExchangeRecord({
    required this.id,
    required this.fromAccountId,
    required this.fromMinor,
    required this.toAccountId,
    required this.toMinor,
    required this.date,
    required this.fromId,
    required this.toId,
    required this.changes,
  });

  final String id;
  final String fromAccountId;

  /// In the currency of its account, like [toMinor].
  final int fromMinor;
  final String toAccountId;
  final int toMinor;

  /// Of the side in the primary currency.
  final LocalDate date;

  /// The transactions. Null only while they are being recorded.
  final String? fromId;
  final String? toId;

  /// What was corrected, the last one first.
  final List<ExchangeChange> changes;
}

/// Throws an [Exception] if the row cannot be read.
ExchangeRecord readExchange(Map<String, Object?> json) => switch (json) {
  {
    'id': final String id,
    'from_account': final String fromAccountId,
    'from_amount': final int fromMinor,
    'to_account': final String toAccountId,
    'to_amount': final int toMinor,
    'date': final String date,
    'from_tx': final String? fromId,
    'to_tx': final String? toId,
    'history': final List<Object?> history,
  } =>
    ExchangeRecord(
      id: id,
      fromAccountId: fromAccountId,
      fromMinor: fromMinor,
      toAccountId: toAccountId,
      toMinor: toMinor,
      date: LocalDate.parse(date),
      fromId: fromId,
      toId: toId,
      changes: [
        for (final change in history.reversed)
          switch (change) {
            {'at': final String at, 'was': final was, 'became': final became} =>
              (
                at: DateTime.parse(at),
                was: _amounts(was),
                became: _amounts(became),
              ),
            _ => throw const FormatException('Not a change of an exchange'),
          },
      ],
    ),
  _ => throw const FormatException('Not an exchange'),
};

ExchangeAmounts _amounts(Object? json) => switch (json) {
  {'from': final from, 'to': final to} => (from: _money(from), to: _money(to)),
  _ => throw const FormatException('Not the amounts of an exchange'),
};

Money _money(Object? json) => switch (json) {
  {'minor': final int minor, 'currency': final String code}
      when currencies.containsKey(code) =>
    Money(minor, currencies[code]!),
  _ => throw const FormatException('Not an amount'),
};
