import 'package:test/test.dart';
import 'package:vektor_core/vektor_core.dart';

const _accountId = '3f2504e0-4f89-41d3-9a0c-0305e82c3301';
const _goalId = '9b2f1c7e-6d3a-4e58-8f41-2a7c5d90be16';

final _eur = currencies['EUR']!;

Money _money(int minor) => Money(minor, _eur);

IncomeRate _rate(String rate, String hours, [String currency = 'EUR']) =>
    IncomeRate(
      rate: Decimal.parse(rate),
      hours: Decimal.parse(hours),
      currency: currencies[currency]!,
    );

List<(String, DomainErrorCode)> _errors(PlanItemData data) => [
  for (final error in data.validate()) (error.field, error.code),
];

MandatoryPayment _payment({
  String name = 'Rent',
  int amount = 30000,
  PaymentFrequency frequency = const EveryPeriod(5),
  LocalDate? from,
  LocalDate? to,
}) => MandatoryPayment(
  name: name,
  amount: _money(amount),
  frequency: frequency,
  accountId: _accountId,
  from: from,
  to: to,
);

Goal _goal(GoalKind kind, {LocalDate? date, int? contribution}) => Goal(
  name: 'Trip',
  accountId: _accountId,
  kind: kind,
  target: _money(120000),
  date: date,
  contribution: contribution == null ? null : _money(contribution),
);

YearlyEvent _event({LocalDate? date, LocalDate? month}) => YearlyEvent(
  name: 'Holiday',
  date: date,
  month: month,
  amount: _money(30000),
  repeats: true,
);

void main() {
  test('S-4f: income as rate x hours is rounded half to even', () {
    expect(_rate('10.25', '0.5').amount(), _money(512));
    expect(_rate('10.35', '0.5').amount(), _money(518));
    expect(_rate('10.251', '0.5').amount(), _money(513));
    expect(_rate('20', '120').amount(), _money(240000));
    expect(
      _rate('10.25', '10', 'JPY').amount(),
      Money(102, currencies['JPY']!),
    );
    expect(
      _rate('1.0005', '1', 'KWD').amount(),
      Money(1000, currencies['KWD']!),
    );
  });

  test('income outside the range of Money is an error', () {
    expect(
      () => _rate('999999999999', '999999999999').amount(),
      throwsRangeError,
    );
  });

  test('S-4h: cautious income above usual is rejected', () {
    const aboveUsual = [('cautious', DomainErrorCode.cautiousAboveUsual)];

    ExpectedIncome income(IncomeValue usual, IncomeValue cautious) =>
        ExpectedIncome(usual: usual, cautious: cautious);

    expect(
      _errors(income(IncomeAmount(_money(1000)), IncomeAmount(_money(1001)))),
      aboveUsual,
    );
    expect(
      _errors(income(IncomeAmount(_money(1000)), _rate('10.01', '1'))),
      aboveUsual,
    );
    expect(
      _errors(income(IncomeAmount(_money(1000)), IncomeAmount(_money(1000)))),
      isEmpty,
    );
    expect(
      _errors(income(IncomeAmount(_money(0)), IncomeAmount(_money(0)))),
      isEmpty,
    );
  });

  test('PlanItemData.validate accepts correct items', () {
    for (final data in <PlanItemData>[
      const IncomeSchedule(day: 31, accountId: _accountId),
      _payment(amount: 0),
      _payment(
        frequency: const EveryNPeriods(periods: 3, day: 5),
        from: LocalDate(2026, 4, 5),
      ),
      _payment(
        frequency: const EveryNPeriods(periods: 120, day: 5),
        from: LocalDate(2026, 4, 5),
      ),
      _payment(frequency: const OnceAYear(month: 2, day: 29)),
      _payment(frequency: SpecificDates([LocalDate(2026, 4, 5)])),
      _payment(from: LocalDate(2026, 4, 5), to: LocalDate(2026, 4, 5)),
      EverydaySpending(_money(80000)),
      _event(date: LocalDate(2026, 5, 20)),
      _event(month: LocalDate(2026, 12, 1)),
      PeopleLine(_money(10000)),
      const ReserveAccount(_accountId),
      _goal(GoalKind.byDate, date: LocalDate(2026, 7, 1)),
      _goal(GoalKind.asap, contribution: 10000),
      Cushion(
        accountId: _accountId,
        size: _money(300000),
        contribution: _money(10000),
      ),
      const Priorities([PriorityRef.payments, PriorityRef.goal(_goalId)]),
    ]) {
      expect(_errors(data), isEmpty, reason: '${data.toJson()}');
    }
  });

  test('PlanItemData.validate names the wrong field', () {
    final tooMuch = _money(maxAmountMinor + 1);

    for (final (data, field) in <(PlanItemData, String)>[
      (const IncomeSchedule(day: 0, accountId: _accountId), 'day'),
      (const IncomeSchedule(day: 32, accountId: _accountId), 'day'),
      (
        ExpectedIncome(
          usual: IncomeAmount(_money(1)),
          cautious: IncomeAmount(_money(-1)),
        ),
        'cautious',
      ),
      (
        ExpectedIncome(
          usual: IncomeAmount(_money(1)),
          cautious: IncomeAmount(Money(1, currencies['USD']!)),
        ),
        'cautious',
      ),
      (
        ExpectedIncome(
          usual: _rate('999999999999', '999999999999'),
          cautious: IncomeAmount(_money(1)),
        ),
        'usual',
      ),
      (_payment(name: '  '), 'name'),
      (_payment(name: 'a' * 201), 'name'),
      (_payment(amount: -1), 'amount'),
      (_payment(frequency: const EveryPeriod(32)), 'frequency.day'),
      (_payment(frequency: const EveryNPeriods(periods: 3, day: 5)), 'from'),
      (
        _payment(
          frequency: const EveryNPeriods(periods: 1, day: 5),
          from: LocalDate(2026, 4, 5),
        ),
        'frequency.periods',
      ),
      (
        _payment(
          frequency: const EveryNPeriods(periods: 121, day: 5),
          from: LocalDate(2026, 4, 5),
        ),
        'frequency.periods',
      ),
      (
        _payment(frequency: const OnceAYear(month: 13, day: 1)),
        'frequency.month',
      ),
      (
        _payment(frequency: const OnceAYear(month: 2, day: 30)),
        'frequency.day',
      ),
      (_payment(frequency: const SpecificDates([])), 'frequency.dates'),
      (
        _payment(
          frequency: SpecificDates([
            LocalDate(2026, 4, 5),
            LocalDate(2026, 4, 5),
          ]),
        ),
        'frequency.dates',
      ),
      (_payment(from: LocalDate(2026, 4, 5), to: LocalDate(2026, 4, 4)), 'to'),
      (EverydaySpending(tooMuch), 'amount'),
      (_event(), 'date'),
      (
        _event(date: LocalDate(2026, 5, 20), month: LocalDate(2026, 5, 1)),
        'date',
      ),
      (_event(month: LocalDate(2026, 5, 2)), 'month'),
      (PeopleLine(_money(-1)), 'amount'),
      (_goal(GoalKind.byDate), 'date'),
      (
        _goal(
          GoalKind.byDate,
          date: LocalDate(2026, 7, 1),
          contribution: 10000,
        ),
        'contribution',
      ),
      (_goal(GoalKind.asap), 'contribution'),
      (
        _goal(GoalKind.asap, date: LocalDate(2026, 7, 1), contribution: 10000),
        'date',
      ),
      (
        Cushion(
          accountId: _accountId,
          size: _money(-1),
          contribution: _money(1),
        ),
        'size',
      ),
      (
        const Priorities([
          PriorityRef.goal(_goalId),
          PriorityRef.line,
          PriorityRef.goal(_goalId),
        ]),
        'order',
      ),
    ]) {
      expect(_errors(data), [
        (field, DomainErrorCode.invalidPayload),
      ], reason: '${data.toJson()}');
    }
  });
}
