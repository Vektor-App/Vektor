import 'package:test/test.dart' hide Skip;
import 'package:vektor_core/vektor_core.dart';
import 'package:vektor_server/src/engine/feed_builder.dart';
import 'package:vektor_server/src/engine/user_state.dart';

import '../support/user_state.dart';

const _rent = 'rent';

/// The initial period from December 3, the payout is on the 15th.
List<String> _payments({
  List<PlanItem>? plan,
  List<ItemMark> marks = const [],
  List<Deviation> deviations = const [],
  String? next = '12-15',
  String now = '12-10 12:00',
}) => [
  for (final PaymentView(:itemId, :occurrence, :amount, :mark, :transactionId)
      in FeedBuilder.build(
        state(
          snapshots: [balance(1000, '12-03 10:00')],
          planItems: plan ?? [item(_rent, payment(300))],
          periods: [initialPeriod('12-03', next: next)],
          itemMarks: marks,
          deviations: deviations,
        ),
        at(now),
      ).current.payments)
    [
      itemId,
      occurrence,
      amount.minor ~/ 100,
      mark.name,
      ?transactionId,
    ].join(' '),
];

ItemMark _mark(MarkKind kind, String date, {String? transactionId}) => ItemMark(
  item: ItemRef(_rent, day(date)),
  kind: kind,
  transactionId: transactionId,
);

PlanItem _of(String id, int dayOfMonth) =>
    item(id, payment(300, frequency: EveryPeriod(dayOfMonth)));

void main() {
  test('the payments of the period have their marks', () {
    expect(_payments(), ['rent 2026-12-08 300 unpaid']);

    for (final (kind, shown) in [
      (MarkKind.paid, 'paid'),
      (MarkKind.skipped, 'skipped'),
      (MarkKind.outside, 'outside'),
      (MarkKind.notMarked, 'unpaid'),
    ]) {
      expect(_payments(marks: [_mark(kind, '12-08')]), [
        'rent 2026-12-08 300 $shown',
      ]);
    }

    expect(
      _payments(marks: [_mark(MarkKind.paid, '12-08', transactionId: 'tx')]),
      ['rent 2026-12-08 300 paid tx'],
    );
  });

  test('they are in the order of their dates', () {
    expect(_payments(plan: [_of('a', 12), _of('c', 5), _of('b', 5)]), [
      'b 2026-12-05 300 unpaid',
      'c 2026-12-05 300 unpaid',
      'a 2026-12-12 300 unpaid',
    ]);
  });

  test('a deviation of the period counts', () {
    for (final (change, shown) in [
      (SetAmount(eur(250)), '250 unpaid'),
      (const Skip(), '300 skipped'),
    ]) {
      final deviation = Deviation(
        id: 'deviation',
        periodId: 'initial',
        item: ItemRef(_rent, day('12-08')),
        change: change,
      );
      expect(_payments(deviations: [deviation]), ['rent 2026-12-08 $shown']);
    }
  });

  test('those of the next period come with a late payout', () {
    final plan = [_of(_rent, 15), _of('gym', 20)];

    expect(_payments(plan: plan, now: '12-15 12:00'), isEmpty);
    expect(_payments(plan: plan, now: '12-16 12:00'), [
      'rent 2026-12-15 300 unpaid',
      'gym 2026-12-20 300 unpaid',
      // Up to a month ahead.
      'rent 2027-01-15 300 unpaid',
    ]);
  });

  test('one that is marked stays when the payout moves before it', () {
    final marks = [_mark(MarkKind.paid, '12-20')];
    final plan = [_of(_rent, 20), _of('gym', 20)];

    expect(_payments(plan: plan, marks: marks), ['rent 2026-12-20 300 paid']);

    // Also after a change of its day.
    final moved = PlanItem(
      id: _rent,
      versions: [
        added(
          payment(300, frequency: const EveryPeriod(20)),
          from: '2026-01-01',
        ),
        changed(
          payment(300, frequency: const EveryPeriod(28)),
          from: '2026-12-10',
        ),
      ],
    );
    expect(_payments(plan: [moved], marks: marks), [
      'rent 2026-12-28 300 paid',
    ]);
  });

  test('without a payout schedule they are those of the month ahead', () {
    expect(_payments(next: null), [
      'rent 2026-12-08 300 unpaid',
      'rent 2027-01-08 300 unpaid',
    ]);
  });
}
