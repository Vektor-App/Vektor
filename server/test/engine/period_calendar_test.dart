import 'package:test/test.dart';
import 'package:vektor_core/vektor_core.dart';
import 'package:vektor_server/src/engine/period_calendar.dart';
import 'package:vektor_server/src/engine/user_state.dart';

import '../support/user_state.dart';

IncomeSchedule _on(int day) => IncomeSchedule(day: day, accountId: card);

List<String> _occurrences(PlanItem item, String from, String to) => [
  for (final date in PeriodCalendar.occurrences(item, day(from), day(to)))
    '$date',
];

void main() {
  test('S-4e: payout day 31 or an item on the payout date', () {
    List<String> from(String first) => [
      for (final date in PeriodCalendar.expectedDates(_on(31), day(first), 4))
        '$date',
    ];
    expect(from('2027-01-31'), [
      '2027-01-31',
      '2027-02-28',
      '2027-03-31',
      '2027-04-30',
    ]);
    expect(from('2028-01-31')[1], '2028-02-29');

    // With payouts on the 15th, in the initial period.
    final rent = item('rent', payment(300, frequency: const EveryPeriod(15)));
    expect(_occurrences(rent, '12-03', '12-15'), isEmpty);
    expect(_occurrences(rent, '12-15', '2027-01-15'), ['2026-12-15']);

    final expected = (expected: day('12-15'), actual: null);
    expect(PeriodCalendar.belongsToNew(day('12-15'), expected), isTrue);
    expect(PeriodCalendar.belongsToNew(day('12-14'), expected), isFalse);
  });

  test('a late or an early payout takes the items between its dates', () {
    final late = (expected: day('12-15'), actual: day('12-18'));
    final early = (expected: day('12-15'), actual: day('12-13'));

    expect(PeriodCalendar.belongsToNew(day('12-16'), late), isTrue);
    expect(PeriodCalendar.belongsToNew(day('12-14'), late), isFalse);
    expect(PeriodCalendar.belongsToNew(day('12-14'), early), isTrue);
    expect(PeriodCalendar.belongsToNew(day('12-12'), early), isFalse);
  });

  test('a new payout day applies after the next payout (AC-156)', () {
    List<String> dates(int dayOfMonth, String next) => [
      for (final date in PeriodCalendar.expectedDates(
        _on(dayOfMonth),
        day(next),
        3,
      ))
        '$date',
    ];

    expect(dates(20, '03-15'), ['2026-03-15', '2026-04-20', '2026-05-20']);
    expect(dates(5, '11-30'), ['2026-11-30', '2026-12-05', '2027-01-05']);
  });

  test('the first payout is the next such day, today included', () {
    String first(int dayOfMonth, String from) =>
        '${PeriodCalendar.firstExpected(_on(dayOfMonth), day(from))}';

    expect(first(20, '03-03'), '2026-03-20');
    expect(first(20, '03-20'), '2026-03-20');
    expect(first(20, '03-21'), '2026-04-20');
    expect(first(5, '12-06'), '2027-01-05');
    expect(first(31, '2027-02-28'), '2027-02-28');
  });

  test('periodOf: a period starts with its payout', () {
    final all = state(
      periods: [
        PeriodRef(
          id: 'initial',
          kind: PeriodKind.initial,
          start: day('12-03'),
          end: day('12-15'),
        ),
        PeriodRef(id: 'open', kind: PeriodKind.regular, start: day('12-15')),
      ],
    );
    String? of(String date) => PeriodCalendar.periodOf(all, day(date))?.id;

    expect(of('12-02'), isNull);
    expect(of('12-03'), 'initial');
    expect(of('12-14'), 'initial');
    expect(of('12-15'), 'open');
    expect(of('2027-12-15'), 'open');
  });

  group('the dates of', () {
    test('a payment of every period, in short months too', () {
      final rent = item('rent', payment(1, frequency: const EveryPeriod(31)));

      expect(_occurrences(rent, '2027-01-31', '2027-05-01'), [
        '2027-01-31',
        '2027-02-28',
        '2027-03-31',
        '2027-04-30',
      ]);
    });

    test('a payment within its validity, both ends included', () {
      final rent = item(
        'rent',
        payment(1, from: day('02-08'), to: day('04-08')),
      );

      expect(_occurrences(rent, '01-01', '12-31'), [
        '2026-02-08',
        '2026-03-08',
        '2026-04-08',
      ]);
    });

    test('every N periods, counted from the first payment', () {
      final insurance = item(
        'insurance',
        payment(
          1,
          frequency: const EveryNPeriods(periods: 3, day: 10),
          from: day('01-20'),
        ),
      );

      // The first 10th on January 20 or later is in February.
      expect(_occurrences(insurance, '01-01', '2027-03-01'), [
        '2026-02-10',
        '2026-05-10',
        '2026-08-10',
        '2026-11-10',
        '2027-02-10',
      ]);
    });

    test('once a year, on February 29 too', () {
      final tax = item(
        'tax',
        payment(1, frequency: const OnceAYear(month: 2, day: 29)),
      );

      expect(_occurrences(tax, '2027-01-01', '2028-12-31'), [
        '2027-02-28',
        '2028-02-29',
      ]);
    });

    test('specific dates, the last day not included', () {
      final course = item(
        'course',
        payment(
          1,
          frequency: SpecificDates([day('12-20'), day('12-05'), day('12-31')]),
        ),
      );

      expect(_occurrences(course, '12-05', '12-31'), [
        '2026-12-05',
        '2026-12-20',
      ]);
    });

    test('an event with a date or a month', () {
      YearlyEvent event({String? date, String? month, bool repeats = true}) =>
          YearlyEvent(
            name: 'Trip',
            date: date == null ? null : day(date),
            month: month == null ? null : day(month),
            amount: eur(300),
            repeats: repeats,
          );
      List<String> of(YearlyEvent event) =>
          _occurrences(item('trip', event), '2025-01-01', '2028-01-01');

      expect(of(event(date: '07-15')), ['2026-07-15', '2027-07-15']);
      expect(of(event(date: '07-15', repeats: false)), ['2026-07-15']);
      expect(of(event(month: '12-01')), ['2026-12-01', '2027-12-01']);
    });

    test('each version until the next one', () {
      final rent = PlanItem(
        id: 'rent',
        versions: [
          added(payment(300), from: '01-01'),
          changed(
            payment(350, frequency: const EveryPeriod(20)),
            from: '03-10',
          ),
          PlanVersion(
            kind: PlanVersionKind.deleted,
            effectiveFrom: day('05-01'),
          ),
        ],
      );

      expect(_occurrences(rent, '01-01', '12-31'), [
        '2026-01-08',
        '2026-02-08',
        '2026-03-08',
        '2026-03-20',
        '2026-04-20',
      ]);
    });
  });
}
