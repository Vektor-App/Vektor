import 'dart:math';

import 'package:test/test.dart';
import 'package:vektor_core/vektor_core.dart';
import 'package:vektor_server/src/engine/period_calendar.dart';
import 'package:vektor_server/src/engine/user_state.dart';

import '../support/user_state.dart';

IncomeSchedule _on(int day) => IncomeSchedule(day: day, accountId: card);

/// With the payout on [day] of each month.
List<PlanItem> _schedule(int day) => [item('schedule', _on(day))];

List<String> _occurrences(PlanItem item, String from, String to) => [
  for (final date in PeriodCalendar.occurrences(item, day(from), day(to)))
    '$date',
];

void main() {
  test('S-4e: payout day 31 or an item on the payout date', () {
    List<String> from(String first) => [
      for (final date in PeriodCalendar.expectedDates(
        _schedule(31),
        day(first),
        4,
      ))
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
        _schedule(dayOfMonth),
        day(next),
        3,
      ))
        '$date',
    ];

    expect(dates(20, '03-15'), ['2026-03-15', '2026-04-20', '2026-05-20']);
    expect(dates(5, '11-30'), ['2026-11-30', '2026-12-05', '2027-01-05']);

    // One payout a month, to an earlier, a later and the last day.
    expect(dates(8, '12-20'), ['2026-12-20', '2027-01-08', '2027-02-08']);
    expect(dates(20, '12-08'), ['2026-12-08', '2027-01-20', '2027-02-20']);
    expect(dates(31, '12-01'), ['2026-12-01', '2027-01-31', '2027-02-28']);
  });

  test(
    'there is one payout a month when a schedule is changed or replaced',
    () {
      List<String> dates(List<PlanItem> items) => [
        for (final date in PeriodCalendar.expectedDates(items, day('01-15'), 4))
          '$date',
      ];
      PlanItem until(String date, {required int onDay}) => PlanItem(
        id: 'old',
        versions: [
          added(_on(onDay), from: '2025-01-01'),
          PlanVersion(
            id: 'end',
            kind: PlanVersionKind.deleted,
            effectiveFrom: day(date),
          ),
        ],
      );
      PlanItem changedFrom(String date, int was, int became) => PlanItem(
        id: 'schedule',
        versions: [
          added(_on(was), from: '2025-01-01'),
          changed(_on(became), from: date),
        ],
      );

      expect(dates([changedFrom('03-10', 15, 20)]), [
        '2026-01-15',
        '2026-02-15',
        '2026-03-20',
        '2026-04-20',
      ]);
      // March already had its payout, or the new day is already over.
      expect(dates([changedFrom('03-16', 15, 20)])[2], '2026-03-15');
      expect(dates([changedFrom('03-10', 25, 5)]).skip(2), [
        '2026-03-25',
        '2026-04-05',
      ]);

      // Another schedule instead of a deleted one.
      expect(
        dates([until('03-16', onDay: 15), item('new', _on(20), from: '03-16')]),
        ['2026-01-15', '2026-02-15', '2026-03-15', '2026-04-20'],
      );
      // Some months without a schedule.
      expect(
        dates([
          until('02-01', onDay: 15),
          item('new', _on(20), from: '2027-06-01'),
        ]),
        ['2026-01-15', '2027-06-20', '2027-07-20', '2027-08-20'],
      );
      expect(dates([until('03-01', onDay: 15)]), ['2026-01-15', '2026-02-15']);
    },
  );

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

    group('every 3 periods when a version changes:', () {
      MandatoryPayment every(int periods, int dayOfMonth, {String? from}) =>
          payment(
            1,
            frequency: EveryNPeriods(periods: periods, day: dayOfMonth),
            from: day(from ?? '01-10'),
          );
      List<String> after(
        MandatoryPayment was,
        List<(MandatoryPayment, String)> changes, [
        String since = '07-01',
      ]) => _occurrences(
        PlanItem(
          id: 'insurance',
          versions: [
            added(was, from: '01-01'),
            for (final (data, from) in changes) changed(data, from: from),
          ],
        ),
        since,
        '2027-05-01',
      );

      test('a new day keeps the months', () {
        expect(after(every(3, 20), [(every(3, 8), '10-10')]), [
          '2026-07-20',
          '2026-10-20',
          '2027-01-08',
          '2027-04-08',
        ]);
        // The first month with the 8th on January 10 or later is February.
        expect(after(every(3, 8), [(every(3, 20), '11-10')]), [
          '2026-08-08',
          '2026-11-08',
          '2027-02-20',
        ]);
        expect(
          after(every(3, 20), [(every(3, 8), '08-10'), (every(3, 9), '10-01')]),
          ['2026-07-20', '2026-10-09', '2027-01-09', '2027-04-09'],
        );
      });

      test('each payment stays, once, whatever the days and the change', () {
        for (final was in [1, 9, 20, 31]) {
          final first = was < 10 ? 2 : 1;

          for (final became in [1, 9, 20, 31]) {
            for (var i = 0; i < 365; i++) {
              final date = DateTime.utc(2026, 2, 10 + i);
              final change = LocalDate(date.year, date.month, date.day);
              final months = [
                for (final date in after(every(3, was), [
                  (every(3, became), '$change'),
                ], '01-01'))
                  date.substring(0, 7),
              ];

              expect(months, [
                for (var month = first; month <= 16; month += 3)
                  month > 12
                      ? '2027-0${month - 12}'
                      : '2026-${'$month'.padLeft(2, '0')}',
              ], reason: '$was -> $became from $change');
            }
          }
        }
      });

      test('a new day before the first payment does not lose it', () {
        final later = [(every(3, 8, from: '2027-01-10'), '12-01')];

        expect(after(every(3, 20, from: '2027-01-10'), later), ['2027-02-08']);
      });

      test('another N or another start begins a new cycle', () {
        expect(after(every(3, 20), [(every(2, 20), '10-25')]), [
          '2026-07-20',
          '2026-10-20',
          '2026-11-20',
          '2027-01-20',
          '2027-03-20',
        ]);
        expect(after(every(3, 20), [(every(3, 20, from: '12-01'), '10-25')]), [
          '2026-07-20',
          '2026-10-20',
          '2026-12-20',
          '2027-03-20',
        ]);
        // From January 10 the first 8th is in February.
        expect(after(every(3, 20), [(every(2, 8), '10-25')]), [
          '2026-07-20',
          '2026-10-20',
          '2026-12-08',
          '2027-02-08',
          '2027-04-08',
        ]);
      });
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
            id: 'version',
            kind: PlanVersionKind.deleted,
            effectiveFrom: day('05-01'),
          ),
        ],
      );

      expect(_occurrences(rent, '01-01', '12-31'), [
        '2026-01-08',
        '2026-02-08',
        '2026-03-08',
        '2026-04-20',
      ]);
    });

    group('a payment of every period once a month when its day changes:', () {
      MandatoryPayment on(
        int day, {
        num amount = 300,
        LocalDate? from,
        LocalDate? to,
      }) => payment(amount, frequency: EveryPeriod(day), from: from, to: to);
      PlanItem changing(PlanItemData was, List<PlanVersion> changes) =>
          PlanItem(
            id: 'rent',
            versions: [
              added(was, from: '01-01'),
              ...changes,
            ],
          );
      List<String> fromNovember(PlanItem item) =>
          _occurrences(item, '11-01', '2027-02-01');

      test('an earlier day', () {
        final rent = changing(on(20), [changed(on(8), from: '12-10')]);

        expect(fromNovember(rent), ['2026-11-20', '2026-12-20', '2027-01-08']);
        // The same dates from the middle of the month.
        expect(_occurrences(rent, '12-15', '2027-01-15'), [
          '2026-12-20',
          '2027-01-08',
        ]);
      });

      test('a later day', () {
        final rent = changing(on(8), [changed(on(20), from: '12-10')]);

        expect(fromNovember(rent), ['2026-11-08', '2026-12-08', '2027-01-20']);
        expect(_occurrences(rent, '12-15', '2027-01-15'), isEmpty);
      });

      test('both days after the change', () {
        final rent = changing(on(20), [changed(on(25), from: '12-10')]);

        expect(fromNovember(rent), ['2026-11-20', '2026-12-25', '2027-01-25']);
      });

      test('the last day of a month', () {
        expect(
          fromNovember(changing(on(31), [changed(on(1), from: '12-10')])),
          ['2026-11-30', '2026-12-31', '2027-01-01'],
        );
        expect(
          fromNovember(changing(on(1), [changed(on(31), from: '11-10')])),
          ['2026-11-01', '2026-12-31', '2027-01-31'],
        );
      });

      test('several changes in one month', () {
        final rent = changing(on(20), [
          changed(on(8), from: '12-10'),
          changed(on(25), from: '12-15'),
        ]);
        expect(fromNovember(rent), ['2026-11-20', '2026-12-25', '2027-01-25']);

        // The version of the 15th day was replaced and never in force.
        final replaced = changing(on(20), [
          changed(on(15), from: '12-10'),
          changed(on(8), from: '12-10'),
        ]);
        expect(fromNovember(replaced), [
          '2026-11-20',
          '2026-12-20',
          '2027-01-08',
        ]);
      });

      test('the amount is that in force on the date', () {
        num? december(PlanItem item) {
          final date = PeriodCalendar.occurrences(
            item,
            day('12-01'),
            day('2027-01-01'),
          ).single;

          return switch (item.at(date)) {
            MandatoryPayment(:final amount) => amount.minor / 100,
            _ => null,
          };
        }

        final earlier = changed(on(8, amount: 350), from: '12-10');
        final later = changed(on(20, amount: 350), from: '12-10');
        // December 20 is after the change, December 8 before it.
        expect(december(changing(on(20), [earlier])), 350);
        expect(december(changing(on(8), [later])), 300);
      });

      test('the old date is not kept after an end of the payment', () {
        final ended = on(8, to: day('12-15'));
        final paused = on(8, from: day('2027-01-01'));

        expect(
          fromNovember(changing(on(20), [changed(ended, from: '12-10')])),
          ['2026-11-20'],
        );
        expect(
          fromNovember(changing(on(20), [changed(paused, from: '12-10')])),
          ['2026-11-20', '2027-01-08'],
        );
        expect(
          fromNovember(
            changing(on(20), [
              PlanVersion(
                id: 'version',
                kind: PlanVersionKind.deleted,
                effectiveFrom: day('12-10'),
              ),
            ]),
          ),
          ['2026-11-20'],
        );
      });

      test('the old date is not kept in a month without a new one', () {
        final yearly = payment(1, frequency: const OnceAYear(month: 6, day: 8));

        expect(
          fromNovember(changing(on(20), [changed(yearly, from: '12-10')])),
          ['2026-11-20'],
        );
      });

      test('the first date is not before the start of the payment', () {
        // The change was made long before, the old day is not used any more.
        final rent = changing(on(20, from: day('2027-01-10')), [
          changed(on(8, from: day('2027-01-10')), from: '12-01'),
        ]);

        expect(_occurrences(rent, '12-01', '2027-03-01'), ['2027-02-08']);
      });

      test('also of every N periods and once a year', () {
        MandatoryPayment quarterly(int dayOfMonth) => payment(
          1,
          frequency: EveryNPeriods(periods: 3, day: dayOfMonth),
          from: day('03-01'),
        );
        MandatoryPayment yearly(int dayOfMonth) =>
            payment(1, frequency: OnceAYear(month: 12, day: dayOfMonth));

        for (final of in [quarterly, yearly]) {
          List<String> december(int was, int became) => _occurrences(
            changing(of(was), [changed(of(became), from: '12-10')]),
            '12-01',
            '2027-01-31',
          );

          expect(december(20, 8), ['2026-12-20']);
          expect(december(8, 20), ['2026-12-08']);
        }
      });
    });
  });

  test('the payouts are counted as they are listed', () {
    final random = Random(1);
    LocalDate date() => LocalDate(
      2026 + random.nextInt(3),
      1 + random.nextInt(12),
      1 + random.nextInt(28),
    );
    PlanItem schedule(String id) => PlanItem(
      id: id,
      versions: [
        for (var i = 0; i < 1 + random.nextInt(3); i++)
          i > 0 && random.nextInt(4) == 0
              ? PlanVersion(
                  id: '$i',
                  kind: PlanVersionKind.deleted,
                  effectiveFrom: date(),
                )
              : changed(
                  IncomeSchedule(day: 1 + random.nextInt(31), accountId: card),
                  from: '${date()}',
                ),
      ],
    );

    for (var i = 0; i < 1000; i++) {
      final items = [schedule('a'), if (random.nextBool()) schedule('b')];
      final (next, from, to) = (date(), date(), date());
      // 60 months are beyond every date here.
      final listed = PeriodCalendar.expectedDates(items, next, 60).where(
        (payout) => payout.compareTo(from) >= 0 && payout.compareTo(to) <= 0,
      );

      expect(
        PeriodCalendar.countPayouts(items, next, from: from, to: to),
        listed.length,
        reason: '$next, from $from to $to',
      );
    }
  });
}
