import '../json_reader.dart';
import '../money/money.dart';
import '../time/local_date.dart';

/// "Can spend" (UC-8).
class CanSpendView {
  const CanSpendView({
    required this.untilPayout,
    this.terms = const [],
    this.nextExpectedPayout,
    this.delayed = false,
    this.balanceAsOf,
  });

  factory CanSpendView.fromJson(
    Object? json, [
    JsonPlace at = const JsonPlace('canSpend'),
  ]) => readObject(
    json,
    at,
    (fields) => CanSpendView(
      untilPayout: fields.required('untilPayout', readTotal),
      terms:
          fields.optional('terms', readKnown(CanSpendTerm.fromJson)) ??
          const [],
      nextExpectedPayout: fields.optional('nextExpectedPayout', readDate),
      delayed: fields.optional('delayed', readBool) ?? false,
      balanceAsOf: fields.optional('balanceAsOf', readMoment),
    ),
  );

  /// The sum of [terms]. Can be negative.
  final Money untilPayout;
  final List<CanSpendTerm> terms;

  /// Null without a payout schedule.
  final LocalDate? nextExpectedPayout;

  /// The expected date has passed and the payout is not confirmed.
  final bool delayed;

  /// Set when a balance it is counted from is older than 3 days: the moment of
  /// the oldest one.
  final DateTime? balanceAsOf;

  /// [untilPayout] by the days up to the expected payout, [today] included,
  /// rounded down. Null on the expected date, after it and without a schedule.
  Money? perDay(LocalDate today) {
    final payout = nextExpectedPayout;
    if (payout == null || delayed) return null;

    final days = today.daysUntil(payout);

    return days > 0 ? untilPayout.divFloor(days) : null;
  }

  Map<String, Object?> toJson() => {
    'untilPayout': untilPayout.toJson(),
    'terms': [for (final term in terms) term.toJson()],
    'nextExpectedPayout': ?nextExpectedPayout?.toString(),
    'delayed': delayed,
    'balanceAsOf': ?balanceAsOf?.toIso8601String(),
  };
}

enum CanSpendTermKind {
  balances,
  reserve,
  contributions,
  payments,
  events,
  line,

  /// Those of the user that are due before the next payout or overdue.
  debts,
}

/// A line of the breakdown. What reduces the number is negative.
class CanSpendTerm {
  const CanSpendTerm({
    required this.kind,
    required this.amount,
    required this.items,
  });

  factory CanSpendTerm.fromJson(
    Object? json, [
    JsonPlace at = const JsonPlace('term'),
  ]) => readObject(
    json,
    at,
    (fields) => CanSpendTerm(
      kind: fields.required('kind', readEnum(CanSpendTermKind.values)),
      amount: fields.required('amount', readTotal),
      items: fields.required('items', readList(CanSpendItem.fromJson)),
    ),
  );

  final CanSpendTermKind kind;

  /// The sum of [items].
  final Money amount;
  final List<CanSpendItem> items;

  Map<String, Object?> toJson() => {
    'kind': kind.name,
    'amount': amount.toJson(),
    'items': [for (final item in items) item.toJson()],
  };
}

class CanSpendItem {
  const CanSpendItem({
    required this.id,
    required this.amount,
    this.occurrence,
    this.planned,
    this.spent,
  });

  factory CanSpendItem.fromJson(
    Object? json, [
    JsonPlace at = const JsonPlace('item'),
  ]) => readObject(
    json,
    at,
    (fields) => CanSpendItem(
      id: fields.required('id', readUuid),
      amount: fields.required('amount', readTotal),
      occurrence: fields.optional('occurrence', readDate),
      planned: fields.optional('planned', readTotal),
      spent: fields.optional('spent', readTotal),
    ),
  );

  /// The account of a balance or of the reserve, the person of a debt, else the
  /// plan item. The name is in the replica.
  final String id;
  final Money amount;

  /// The date of a payment or an event, the expected one of a debt.
  final LocalDate? occurrence;

  /// Of an event, of the line and of a contribution in the current period.
  /// [amount] is what is left of it after [spent], for a contribution after what
  /// is deposited, not below 0.
  ///
  /// In an allocation [amount] is all that the plan needs. There [planned] is a
  /// contribution before its one-off change, and [spent] is what was paid for a
  /// payment or an event before the payout came.
  final Money? planned;
  final Money? spent;

  Map<String, Object?> toJson() => {
    'id': id,
    'amount': amount.toJson(),
    'occurrence': ?occurrence?.toString(),
    'planned': ?planned?.toJson(),
    'spent': ?spent?.toJson(),
  };
}
