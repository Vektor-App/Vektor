import 'dart:math';

import 'package:vektor_core/vektor_core.dart';

import 'user_state.dart';

/// The debts with people outside the app (UC-20).
abstract final class DebtLedger {
  /// What is open with each person who has records, archived or not.
  static List<DebtView> views(UserState state) => [
    for (final MapEntry(key: id, value: records) in _byPerson(
      state.debts,
    ).entries)
      _view(id, records, Money(0, state.currency)),
  ];

  /// The debts of the user that "can spend" is without: those due before [to],
  /// and when the payout is late, also those due up to [today].
  static List<CanSpendItem> untilPayout(
    UserState state,
    LocalDate to,
    LocalDate today,
  ) => _dated(
    state,
    (part, date) =>
        part.amount.isNegative &&
        (date.compareTo(to) < 0 || date.compareTo(today) <= 0),
  );

  /// The debts that change what is left after the payout of [from], up to the
  /// next one on [end], without it. What the user had to give back by [today] is
  /// in "can spend", and nothing counts on what is overdue to the user.
  /// [isNext]: it is the next payout, so what the user gets back before it counts
  /// there.
  static List<CanSpendItem> between(
    UserState state,
    LocalDate from,
    LocalDate end,
    LocalDate today, {
    required bool isNext,
  }) => _dated(
    state,
    (part, date) =>
        date.compareTo(today) >= (part.amount.isNegative ? 1 : 0) &&
        date.compareTo(end) < 0 &&
        (date.compareTo(from) >= 0 || isNext && !part.amount.isNegative),
  );

  static List<CanSpendItem> _dated(
    UserState state,
    bool Function(DebtPart part, LocalDate date) isMeant,
  ) => [
    for (final MapEntry(key: id, value: records) in _byPerson(
      state.debts.where((record) => record.isActive),
    ).entries)
      for (final part in _view(id, records, Money(0, state.currency)).parts)
        if (part.expectedDate case final date? when isMeant(part, date))
          CanSpendItem(id: id, amount: part.amount, occurrence: date),
  ]..sort((a, b) => a.occurrence!.compareTo(b.occurrence!));

  static Map<String, List<DebtRecord>> _byPerson(Iterable<DebtRecord> records) {
    final sorted = <String, List<DebtRecord>>{};

    for (final record in records) {
      (sorted[record.counterpartyId] ??= []).add(record);
    }

    return sorted;
  }

  /// Each record first closes what is open the other way, the nearest expected
  /// date first, and the rest of it is open then. By date, not in the order in
  /// which they were entered: a loan can be entered after its repayment.
  static DebtView _view(String id, List<DebtRecord> records, Money zero) {
    final open = <DebtPart>[];

    for (final record in [...records]..sort(_byDate)) {
      final DebtRecord(:kind, :amount, :expectedDate) = record;
      var rest = amount;

      while (rest.minor > 0 &&
          open.isNotEmpty &&
          open.first.amount.isNegative == kind.isGiven) {
        final DebtPart(:recordId, amount: was, expectedDate: due) = open
            .removeAt(0);
        final closed = Money(min(was.minor.abs(), rest.minor), zero.currency);
        rest -= closed;
        final left = kind.isGiven ? was + closed : was - closed;

        if (left.minor != 0) {
          open.insert(
            0,
            DebtPart(recordId: recordId, amount: left, expectedDate: due),
          );
        }
      }

      if (rest.minor == 0) continue;

      final part = DebtPart(
        recordId: record.id,
        amount: kind.isGiven ? rest : zero - rest,
        expectedDate: expectedDate,
      );
      final after = open.indexWhere(
        (other) => _compareDue(part.expectedDate, other.expectedDate) < 0,
      );
      open.insert(after < 0 ? open.length : after, part);
    }

    return DebtView(
      counterpartyId: id,
      balance: open.fold(zero, (sum, part) => sum + part.amount),
      parts: open,
    );
  }

  /// A repayment comes after the loans of its day.
  static int _byDate(DebtRecord a, DebtRecord b) => [
    a.date.compareTo(b.date),
    a.kind.index - b.kind.index,
    _compareDue(a.expectedDate, b.expectedDate),
    a.amount.minor.compareTo(b.amount.minor),
    a.id.compareTo(b.id),
  ].firstWhere((order) => order != 0, orElse: () => 0);

  /// Without a date last.
  static int _compareDue(LocalDate? a, LocalDate? b) => switch ((a, b)) {
    (final a?, final b?) => a.compareTo(b),
    (null, null) => 0,
    (null, _) => 1,
    (_, null) => -1,
  };
}
