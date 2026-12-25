import 'package:test/test.dart';
import 'package:vektor_core/vektor_core.dart';

const _rent = '00000000-0000-4000-8000-000000000001';
const _food = '00000000-0000-4000-8000-000000000002';
const _party = '00000000-0000-4000-8000-000000000003';
const _gift = '00000000-0000-4000-8000-000000000004';
const _line = '00000000-0000-4000-8000-000000000005';
const _cushion = '00000000-0000-4000-8000-000000000006';
const _bike = '00000000-0000-4000-8000-000000000007';
const _trip = '00000000-0000-4000-8000-000000000008';

Money _eur(num amount) => Money((amount * 100).round(), currencies['EUR']!);

PayoutDeduction _group(
  PayoutDeductionKind kind,
  Map<(String, String?), (num, num?)> items,
) => PayoutDeduction(
  kind: kind,
  amount: _eur(-items.values.fold<num>(0, (sum, item) => sum + item.$1)),
  items: [
    for (final MapEntry(key: (id, date), value: (amount, spent))
        in items.entries)
      CanSpendItem(
        id: id,
        amount: _eur(-amount),
        occurrence: date == null ? null : LocalDate.parse(date),
        spent: spent == null ? null : _eur(spent),
      ),
  ],
);

const _order = [
  PriorityRef.payments,
  PriorityRef.everyday,
  PriorityRef.events,
  PriorityRef.line,
  PriorityRef.cushion,
  PriorityRef.goal(_bike),
  PriorityRef.goal(_trip),
];

/// The plan is 1800: rent 300, food 900, three events of 50, the line of 100,
/// the cushion 150, the bike 120 and the trip 80.
AllocationView _of(
  num payout, {
  List<PriorityRef> order = _order,
  num paidAhead = 0,
  Map<ItemRef, Money> used = const {},
  num? extra,
  Map<ItemRef, LocalDate> moved = const {},
}) => AllocationView.of(
  _eur(payout),
  [
    _group(PayoutDeductionKind.payments, {
      (_rent, '2027-01-20'): (300, paidAhead == 0 ? null : paidAhead),
    }),
    _group(PayoutDeductionKind.everyday, {(_food, null): (900, null)}),
    _group(PayoutDeductionKind.events, {
      (_party, '2027-01-20'): (50, null),
      (_gift, '2027-01-20'): (50, null),
      (_party, '2027-01-25'): (50, null),
    }),
    _group(PayoutDeductionKind.line, {(_line, null): (100, null)}),
    _group(PayoutDeductionKind.contributions, {
      (_cushion, null): (150, null),
      (_bike, null): (120, null),
      (_trip, null): (80, null),
    }),
  ],
  order: order,
  cushionId: _cushion,
  used: used,
  extra: extra == null ? null : _eur(extra),
  moved: moved,
);

/// The cuts: item, day, from, to.
List<(String, String?, num, num)> _cuts(AllocationView view) => [
  for (final AllocationCut(:item, :from, :to) in view.cuts)
    (
      item.itemId,
      item.occurrence?.toString(),
      from.minor / 100,
      to.minor / 100,
    ),
];

num _sum(AllocationView view) => view.cuts.fold(
  0,
  (sum, cut) => sum + (cut.from.minor - cut.to.minor) / 100,
);

void main() {
  test('S-10d: the cuts come from the end of the order', () {
    expect(_of(1500).free, _eur(-300));
    expect(_cuts(_of(1500)), [
      (_trip, null, 80, 0),
      (_bike, null, 120, 0),
      (_cushion, null, 150, 50),
    ]);
    expect(_cuts(_of(1799.99)), [(_trip, null, 80, 79.99)]);

    // The latest event first, of one day the last id.
    expect(_cuts(_of(1230)).skip(3), [
      (_line, null, 100, 0),
      (_party, '2027-01-25', 50, 0),
      (_gift, '2027-01-20', 50, 0),
      (_party, '2027-01-20', 50, 30),
    ]);

    final other = _of(
      1500,
      order: const [
        PriorityRef.goal(_trip),
        PriorityRef.cushion,
        PriorityRef.payments,
        PriorityRef.goal(_bike),
        PriorityRef.line,
        PriorityRef.events,
        PriorityRef.everyday,
      ],
    );
    expect(_cuts(other), [(_food, null, 900, 600)]);
  });

  test('S-10d: the cuts are what is short, a payment is not among them', () {
    for (var payout = 300; payout < 1800; payout += 50) {
      expect(_sum(_of(payout)), 1800 - payout, reason: '$payout');
    }

    final last = _of(100, order: [..._order.skip(1), PriorityRef.payments]);
    expect(last.free, _eur(-1700));
    expect(_sum(last), 1500);
    expect(last.cuts.map((cut) => cut.item.itemId), isNot(contains(_rent)));
  });

  test('S-10d: what is used already is not cut', () {
    final view = _of(
      1500,
      used: {
        const ItemRef(_trip): _eur(80),
        const ItemRef(_bike): _eur(100),
        ItemRef(_party, LocalDate(2027, 1, 25)): _eur(500),
        // More came back than was spent.
        const ItemRef(_cushion): _eur(-40),
      },
    );
    expect(_cuts(view), [
      (_bike, null, 120, 100),
      (_cushion, null, 150, 0),
      (_line, null, 100, 0),
      (_gift, '2027-01-20', 50, 20),
    ]);
  });

  test('S-10d: the latest event is that with the latest day now', () {
    final view = _of(
      1300,
      moved: {ItemRef(_gift, LocalDate(2027, 1, 20)): LocalDate(2027, 2, 1)},
    );

    // Its planned day says which one it is.
    expect(_cuts(view).skip(4), [(_gift, '2027-01-20', 50, 0)]);
  });

  test('S-10d: what the cuts do not cover is left of the shortfall', () {
    final view = _of(100);

    // Only the rent: the user has to change it.
    expect(-view.free.minor / 100 - _sum(view), 200);
  });

  test('S-10e: more than a contribution is contributed too', () {
    expect(_of(2000, extra: 150).free, _eur(50));
    expect(_of(2000, extra: 150).cuts, isEmpty);

    final view = _of(2000, extra: 250);
    expect((view.free, view.extra), (_eur(-50), _eur(250)));
    expect(_cuts(view), [(_trip, null, 80, 30)]);
  });

  test('S-10e: more than the plan is not allocated', () {
    for (final (payout, free) in [(2000, 200), (1800, 0)]) {
      expect(_of(payout).free, _eur(free));
      expect(_of(payout).cuts, isEmpty);
    }
  });

  test('S-5d: what was paid before does not need the payout', () {
    expect(_of(1500, paidAhead: 300).free, _eur(0));
    expect(_of(1400, paidAhead: 300).free, _eur(-100));
  });
}
