import '../errors/domain_error.dart';
import '../json_reader.dart';
import '../limits.dart';
import '../money/money.dart';
import '../time/local_date.dart';
import 'income_value.dart';
import 'payment_frequency.dart';
import 'priority_ref.dart';

/// The content of one version of a plan item (D-8).
sealed class PlanItemData {
  const PlanItemData();

  /// Checks only the form of the JSON; the values are checked by [validate].
  factory PlanItemData.fromJson(
    Object? json, [
    JsonPlace at = const JsonPlace('data'),
  ]) => readObject(
    json,
    at,
    (fields) => switch (fields.required('type', readString)) {
      'incomeSchedule' => IncomeSchedule(
        day: fields.required('day', readInt),
        accountId: fields.required('accountId', readUuid),
      ),
      'expectedIncome' => ExpectedIncome(
        usual: fields.required('usual', IncomeValue.fromJson),
        cautious: fields.required('cautious', IncomeValue.fromJson),
      ),
      'mandatoryPayment' => MandatoryPayment(
        name: fields.required('name', readString),
        amount: fields.required('amount', readMoney),
        frequency: fields.required('frequency', PaymentFrequency.fromJson),
        accountId: fields.required('accountId', readUuid),
        from: fields.optional('from', readDate),
        to: fields.optional('to', readDate),
      ),
      'everydaySpending' => EverydaySpending(
        fields.required('amount', readMoney),
      ),
      'yearlyEvent' => YearlyEvent(
        name: fields.required('name', readString),
        date: fields.optional('date', readDate),
        month: fields.optional('month', readDate),
        amount: fields.required('amount', readMoney),
        repeats: fields.required('repeats', readBool),
      ),
      'peopleLine' => PeopleLine(fields.required('amount', readMoney)),
      'reserveAccount' => ReserveAccount(
        fields.required('accountId', readUuid),
      ),
      'goal' => Goal(
        name: fields.required('name', readString),
        accountId: fields.required('accountId', readUuid),
        kind: fields.required('kind', readEnum(GoalKind.values)),
        target: fields.required('target', readMoney),
        date: fields.optional('date', readDate),
        contribution: fields.optional('contribution', readMoney),
      ),
      'cushion' => Cushion(
        accountId: fields.required('accountId', readUuid),
        size: fields.required('size', readMoney),
        contribution: fields.required('contribution', readMoney),
      ),
      'priorities' => Priorities(
        fields.required('order', readList(PriorityRef.fromJson)),
      ),
      _ => throw fields.invalid('type'),
    },
  );

  /// The kind of the plan item: `type` in the JSON.
  String get type => toJson()['type']! as String;

  /// Empty when the data can be saved. Rules that need the current date or
  /// other rows are checked by the server.
  List<FieldError> validate();

  Map<String, Object?> toJson();
}

class IncomeSchedule extends PlanItemData {
  const IncomeSchedule({required this.day, required this.accountId});

  final int day;
  final String accountId;

  @override
  List<FieldError> validate() => [
    if (day < 1 || day > 31) const FieldError('day'),
  ];

  @override
  Map<String, Object?> toJson() => {
    'type': 'incomeSchedule',
    'day': day,
    'accountId': accountId,
  };
}

class ExpectedIncome extends PlanItemData {
  const ExpectedIncome({required this.usual, required this.cautious});

  final IncomeValue usual;
  final IncomeValue cautious;

  @override
  List<FieldError> validate() {
    final usualAmount = _amountOrNull(usual);
    final cautiousAmount = _amountOrNull(cautious);
    final errors = [
      ..._amount('usual', usualAmount),
      ..._amount('cautious', cautiousAmount),
    ];

    if (usualAmount == null || cautiousAmount == null || errors.isNotEmpty) {
      return errors;
    }

    return [
      if (cautiousAmount.currency != usualAmount.currency)
        const FieldError('cautious')
      else if ((usualAmount - cautiousAmount).isNegative)
        const FieldError('cautious', DomainErrorCode.cautiousAboveUsual),
    ];
  }

  @override
  Map<String, Object?> toJson() => {
    'type': 'expectedIncome',
    'usual': usual.toJson(),
    'cautious': cautious.toJson(),
  };
}

class MandatoryPayment extends PlanItemData {
  const MandatoryPayment({
    required this.name,
    required this.amount,
    required this.frequency,
    required this.accountId,
    this.from,
    this.to,
  });

  final String name;
  final Money amount;
  final PaymentFrequency frequency;
  final String accountId;
  final LocalDate? from;
  final LocalDate? to;

  @override
  List<FieldError> validate() {
    final from = this.from;
    final to = this.to;

    return [
      ..._name(name),
      ..._amount('amount', amount),
      for (final error in frequency.validate())
        FieldError('frequency.${error.field}', error.code),
      if (from == null && frequency is EveryNPeriods ||
          from != null && from.year > maxPlanYear)
        const FieldError('from'),
      if (from != null && to != null && to.compareTo(from) < 0)
        const FieldError('to'),
    ];
  }

  @override
  Map<String, Object?> toJson() => {
    'type': 'mandatoryPayment',
    'name': name,
    'amount': amount.toJson(),
    'frequency': frequency.toJson(),
    'accountId': accountId,
    'from': ?from?.toString(),
    'to': ?to?.toString(),
  };
}

class EverydaySpending extends PlanItemData {
  const EverydaySpending(this.amount);

  final Money amount;

  @override
  List<FieldError> validate() => _amount('amount', amount);

  @override
  Map<String, Object?> toJson() => {
    'type': 'everydaySpending',
    'amount': amount.toJson(),
  };
}

/// Has either a [date] or a [month], given by its first day.
class YearlyEvent extends PlanItemData {
  const YearlyEvent({
    required this.name,
    this.date,
    this.month,
    required this.amount,
    required this.repeats,
  });

  final String name;
  final LocalDate? date;
  final LocalDate? month;
  final Money amount;
  final bool repeats;

  @override
  List<FieldError> validate() => [
    ..._name(name),
    if ((date == null) == (month == null)) const FieldError('date'),
    if (month case LocalDate(:final day) when day != 1)
      const FieldError('month'),
    ..._amount('amount', amount),
  ];

  @override
  Map<String, Object?> toJson() => {
    'type': 'yearlyEvent',
    'name': name,
    'date': ?date?.toString(),
    'month': ?month?.toString(),
    'amount': amount.toJson(),
    'repeats': repeats,
  };
}

class PeopleLine extends PlanItemData {
  const PeopleLine(this.amount);

  final Money amount;

  @override
  List<FieldError> validate() => _amount('amount', amount);

  @override
  Map<String, Object?> toJson() => {
    'type': 'peopleLine',
    'amount': amount.toJson(),
  };
}

class ReserveAccount extends PlanItemData {
  const ReserveAccount(this.accountId);

  final String accountId;

  @override
  List<FieldError> validate() => const [];

  @override
  Map<String, Object?> toJson() => {
    'type': 'reserveAccount',
    'accountId': accountId,
  };
}

enum GoalKind { byDate, asap }

class Goal extends PlanItemData {
  const Goal({
    required this.name,
    required this.accountId,
    required this.kind,
    required this.target,
    this.date,
    this.contribution,
  });

  final String name;
  final String accountId;
  final GoalKind kind;
  final Money target;

  /// Only for [GoalKind.byDate].
  final LocalDate? date;

  /// Only for [GoalKind.asap]; for the other kind it is computed.
  final Money? contribution;

  @override
  List<FieldError> validate() {
    final contribution = this.contribution;

    return [
      ..._name(name),
      ..._amount('target', target),
      if ((date != null) != (kind == GoalKind.byDate)) const FieldError('date'),
      if ((contribution != null) != (kind == GoalKind.asap))
        const FieldError('contribution')
      else if (contribution != null)
        ..._amount('contribution', contribution),
    ];
  }

  @override
  Map<String, Object?> toJson() => {
    'type': 'goal',
    'name': name,
    'accountId': accountId,
    'kind': kind.name,
    'target': target.toJson(),
    'date': ?date?.toString(),
    'contribution': ?contribution?.toJson(),
  };
}

class Cushion extends PlanItemData {
  const Cushion({
    required this.accountId,
    required this.size,
    required this.contribution,
  });

  final String accountId;
  final Money size;
  final Money contribution;

  @override
  List<FieldError> validate() => [
    ..._amount('size', size),
    ..._amount('contribution', contribution),
  ];

  @override
  Map<String, Object?> toJson() => {
    'type': 'cushion',
    'accountId': accountId,
    'size': size.toJson(),
    'contribution': contribution.toJson(),
  };
}

class Priorities extends PlanItemData {
  const Priorities(this.order);

  /// The most important first.
  final List<PriorityRef> order;

  @override
  List<FieldError> validate() => [
    if (order.toSet().length != order.length) const FieldError('order'),
  ];

  @override
  Map<String, Object?> toJson() => {
    'type': 'priorities',
    'order': [for (final ref in order) ref.toJson()],
  };
}

List<FieldError> _name(String name) => [
  if (!isName(name)) const FieldError('name'),
];

/// Null when the amount does not fit into [Money].
Money? _amountOrNull(IncomeValue income) {
  try {
    return income.amount();
  } on RangeError {
    return null;
  }
}

List<FieldError> _amount(String field, Money? amount) => [
  if (amount == null || amount.isNegative || amount.minor > maxAmountMinor)
    FieldError(field),
];
