import 'package:test/test.dart';
import 'package:vektor_app/src/local/account_transaction.dart';
import 'package:vektor_app/src/local/item_mark.dart';
import 'package:vektor_app/src/ui/payout/allocation_result.dart';
import 'package:vektor_app/src/ui/payout/payout_plan.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../support/forecast.dart';
import '../../support/payout.dart';

String _id(int n) => '00000000-0000-4000-8000-${'$n'.padLeft(12, '0')}';

final PayoutItems _ids = (
  rent: _id(1),
  phone: _id(2),
  gym: _id(3),
  gift: _id(4),
  everyday: _id(5),
  line: _id(6),
  cushion: _id(7),
  trip: _id(8),
  laptop: _id(9),
  pillow: _id(10),
);

final _items = [
  for (final (id, data) in [
    (
      _ids.cushion,
      Cushion(
        accountId: _ids.pillow,
        size: euros(3000),
        contribution: euros(250),
      ),
    ),
    (
      _ids.trip,
      Goal(
        name: 'Summer trip',
        accountId: _ids.pillow,
        kind: GoalKind.byDate,
        target: euros(1200),
        date: LocalDate(2027, 7, 1),
      ),
    ),
    (
      _ids.laptop,
      Goal(
        name: 'Laptop',
        accountId: _ids.pillow,
        kind: GoalKind.asap,
        target: euros(900),
        contribution: euros(100),
      ),
    ),
  ])
    PlanItem(
      id: id,
      versions: [
        PlanVersion(
          id: id,
          kind: PlanVersionKind.added,
          effectiveFrom: LocalDate(2026, 11, 1),
          data: data,
        ),
      ],
    ),
];

PayoutPlan _plan(
  FeedView feed, {
  LocalDate? expected,
  LocalDate? actual,
  List<ItemMark> marks = const [],
  List<(SavingsTarget, num, LocalDate)> deposits = const [],
  List<(SavingsTarget, num, LocalDate)> events = const [],
}) => PayoutPlan(
  feed: feed,
  items: _items,
  accounts: const [],
  inflowId: null,
  marks: marks,
  transfers: [
    for (final (i, (target, amount, _)) in deposits.indexed)
      (
        debitId: _id(100 + i),
        creditId: null,
        otherAccountId: _ids.pillow,
        assignment: ToSavings([Split(target, euros(amount))]),
        isByRule: false,
      ),
  ],
  savingsEvents: [
    for (final (i, (target, amount, day)) in events.indexed)
      (
        id: _id(300 + i),
        target: target,
        isOpening: false,
        isCancel: amount > 0,
        amount: euros(amount).minor,
        was: 0,
        became: 0,
        reason: null,
        recoveryDate: null,
        transactionId: _id(400 + i),
        at: DateTime.utc(day.year, day.month, day.day, 12),
      ),
  ],
  timeZone: 'Europe/Berlin',
  transactions: [
    for (final (i, (_, amount, day)) in deposits.indexed)
      AccountTransaction(
        id: _id(100 + i),
        accountId: _id(11),
        minor: -euros(amount).minor,
        occurredOn: day,
        occurredAt: null,
        source: BalanceSource.manual,
        kind: TransactionKind.everyday,
        assignment: null,
        merchant: null,
        isHold: false,
        transferId: _id(200 + i),
        isMerged: false,
      ),
  ],
  expected: expected ?? payday,
  actual: actual ?? payday,
);

/// What `AllocationView` has for the item, above zero.
num? _of(AllocationView view, String id) => [
  for (final PayoutDeduction(:items) in view.deductions)
    for (final item in items)
      if (item.id == id) item.amount.minor / -100,
].firstOrNull;

/// How much of the rest each pot can take, by its item.
Map<String, Money> _rooms(PayoutPlan plan, AllocationView view) => {
  for (final MapEntry(key: target, value: room) in surplusRooms(
    plan.order,
    plan.feed.savings,
    view.free,
    (pot) => plan.roomOf(pot, view),
  ).entries)
    target.itemId ?? _ids.cushion: room,
};

void main() {
  test(
    'S-10 what was not marked stays open, with what can be done with it',
    () {
      final plan = _plan(withPayoutToConfirm(emptyFeed, _ids, open: true));

      expect(
        [
          for (final OpenItem(:ref, :kind, :amount, :canBeCarried)
              in plan.openItems)
            (ref.itemId, kind, amount.minor, canBeCarried),
        ],
        [
          (_ids.gym, PayoutDeductionKind.payments, 4000, true),
          (_ids.gift, PayoutDeductionKind.events, 15000, true),
          (_ids.cushion, PayoutDeductionKind.contributions, 25000, true),
          // The next contributions to a goal by a date catch up.
          (_ids.trip, PayoutDeductionKind.contributions, 11250, false),
        ],
      );
      expect(plan.toReserve, euros(180));
    },
  );

  test('S-10 the initial period closes without a list', () {
    final plan = _plan(
      withPayoutToConfirm(emptyFeed, _ids, open: true, isInitial: true),
    );

    expect(plan.openItems, isEmpty);
    expect(plan.toReserve, euros(0));
  });

  test('S-10 an item that was carried over is not carried again', () {
    final plan = _plan(
      withPayoutToConfirm(emptyFeed, _ids, open: true),
      marks: [
        (
          item: ItemRef(_ids.gym, LocalDate(2026, 12, 10)),
          periodId: _id(20),
          kind: ItemMarkKind.carried,
          carriedTo: _id(21),
        ),
      ],
    );

    expect(plan.openItems.first.canBeCarried, isFalse);
  });

  test('S-10 the list depends on the day of the payout', () {
    // The gym is on December 10, the gift on December 9.
    List<String> on(LocalDate actual) => [
      for (final item in _plan(
        withPayoutToConfirm(emptyFeed, _ids, open: true),
        actual: actual,
      ).openItems)
        item.ref.itemId,
    ];

    expect(on(LocalDate(2026, 12, 11)), contains(_ids.gym));
    expect(on(LocalDate(2026, 12, 10)), isNot(contains(_ids.gym)));
    expect(on(LocalDate(2026, 12, 10)), contains(_ids.gift));
  });

  test(
    'S-10 a payment that came after an early payout is of the new period',
    () {
      final plan = _plan(
        withPayoutToConfirm(emptyFeed, _ids, open: true),
        actual: LocalDate(2026, 12, 10),
      );
      final view = plan.allocation(euros(3000))!;

      // The rent, the phone, the gym of January and the one of December 10.
      expect(view.deductions.first.amount, euros(-920));
    },
  );

  test(
    'S-10 money set aside from the day of the payout is of the new period',
    () {
      final feed = withPayoutToConfirm(
        emptyFeed,
        _ids,
        open: true,
        cushionDeposited: 250,
      );
      List<(SavingsTarget, num, LocalDate)> on(LocalDate day) => [
        (SavingsTarget.cushion, 250, day),
      ];
      bool isOpen(PayoutPlan plan) =>
          plan.openItems.any((item) => item.ref.itemId == _ids.cushion);

      expect(
        isOpen(_plan(feed, deposits: on(LocalDate(2026, 12, 23)))),
        isFalse,
      );
      expect(isOpen(_plan(feed, deposits: on(payday))), isTrue);
    },
  );

  test('S-10 AC-20 a payout below the plan is short, the last item is cut', () {
    final view = _plan(withPayoutToConfirm(emptyFeed, _ids))
        .allocation(euros(2500))!;

    expect(view.free, euros(-42.5));
    final cut = view.cuts.single;
    expect(cut.item, ItemRef(_ids.laptop));
    expect((cut.from, cut.to), (euros(100), euros(57.5)));
  });

  test('S-10 AC-58 what is above the plan is not allocated', () {
    final plan = _plan(withPayoutToConfirm(emptyFeed, _ids));
    final view = plan.allocation(euros(2700))!;

    expect(view.free, euros(157.5));
    expect(view.cuts, isEmpty);
    expect(_rooms(plan, view), {
      _ids.cushion: euros(157.5),
      _ids.trip: euros(157.5),
      _ids.laptop: euros(157.5),
    });

    // Of the 600 that the laptop still needs 100 are planned.
    final large = plan.allocation(euros(5000))!;
    expect(_rooms(plan, large)[_ids.laptop], euros(500));
  });

  test('S-10 what is carried over is taken from the payout too', () {
    final plan = _plan(withPayoutToConfirm(emptyFeed, _ids, open: true));
    final view = plan.allocation(
      euros(3000),
      carried: {
        ItemRef(_ids.gym, LocalDate(2026, 12, 10)),
        ItemRef(_ids.gift, LocalDate(2026, 12, 9)),
        ItemRef(_ids.cushion),
      },
    )!;

    expect(view.deductions.first.amount, euros(-920));
    expect(_of(view, _ids.gift), 150);
    expect(_of(view, _ids.cushion), 500);
  });

  test('S-10 a goal by a date catches up what was not set aside', () {
    // 787.50 are missing, and 6 payouts are left with this one.
    final open = _plan(withPayoutToConfirm(emptyFeed, _ids, open: true));

    expect(_of(open.allocation(euros(3000))!, _ids.trip), 131.25);
  });

  test('S-10 an edited amount takes the place of the planned one', () {
    final view = _plan(withPayoutToConfirm(emptyFeed, _ids))
        .allocation(euros(2500), edited: {ItemRef(_ids.everyday): euros(800)})!;

    expect(view.free, euros(57.5));
    expect(view.cuts, isEmpty);
  });

  test('S-10 the rest of the contribution of a goal is carried over', () {
    final plan = _plan(
      withPayoutToConfirm(emptyFeed, _ids, open: true, laptopDeposited: 40),
    );
    final view = plan.allocation(euros(3000), carried: {ItemRef(_ids.laptop)})!;

    expect(plan.openItems.last.amount, euros(60));
    expect(_of(view, _ids.laptop), 160);
  });

  test('S-10 what is set aside early above the contribution is not free', () {
    final plan = _plan(
      withPayoutToConfirm(emptyFeed, _ids, open: true, cushionDeposited: 400),
      deposits: [(SavingsTarget.cushion, 400, payday)],
    );

    // 2,561.25 are planned, 400 instead of 250 have gone to the cushion.
    expect(plan.allocation(euros(3000))!.free, euros(288.75));
  });

  test('S-10 what is set aside early counts against the edited amount', () {
    final plan = _plan(
      withPayoutToConfirm(emptyFeed, _ids, open: true, cushionDeposited: 400),
      deposits: [(SavingsTarget.cushion, 400, payday)],
    );
    num freeWith(num cushion) =>
        plan
            .allocation(
              euros(3000),
              edited: {ItemRef(_ids.cushion): euros(cushion)},
            )!
            .free
            .minor /
        100;

    // 2,311.25 without the cushion, and the larger of the two for it.
    expect(freeWith(500), 188.75);
    expect(freeWith(100), 288.75);
  });

  test('S-10 AC-58 a goal can take what it needs beyond what it has', () {
    final plan = _plan(
      withPayoutToConfirm(emptyFeed, _ids, laptopDeposited: 250),
      deposits: [(SavingsTarget.goal(_ids.laptop), 250, payday)],
    );

    // 850 before the payout, and 250 of them are there, not only the 100.
    expect(
      _rooms(plan, plan.allocation(euros(5000))!)[_ids.laptop],
      euros(600),
    );
  });

  test('S-10 a goal does not get more than it needs', () {
    final view = _plan(withPayoutToConfirm(emptyFeed, _ids))
        .allocation(euros(5000), edited: {ItemRef(_ids.laptop): euros(1000)})!;

    expect(_of(view, _ids.laptop), 600);
  });

  test('S-10 a purchase of the new period leaves the contributions', () {
    // 300 are in the laptop after the purchase, 820 were there before it.
    final target = SavingsTarget.goal(_ids.laptop);
    PayoutPlan plan(LocalDate day) => _plan(
      withPayoutToConfirm(emptyFeed, _ids, open: true, laptopDeposited: 0),
      events: [(target, -520, day)],
    );

    final late = plan(payday);
    final view = late.allocation(euros(5000))!;
    expect(late.openItems.last.amount, euros(80));
    expect(_of(view, _ids.laptop), 80);
    // What it took can be set aside again.
    expect(_rooms(late, view)[_ids.laptop], euros(520));

    final before = plan(LocalDate(2026, 12, 23));
    expect(before.openItems.last.amount, euros(100));
    expect(_of(before.allocation(euros(5000))!, _ids.laptop), 100);
  });

  test('S-10 a closed goal has no place in the order', () {
    final feed = withPayoutToConfirm(emptyFeed, _ids);
    final goal = PriorityRef.goal(_ids.laptop);

    expect(_plan(feed).order, contains(goal));
    feed.savings.removeWhere((view) => view.itemId == _ids.laptop);
    expect(_plan(feed).order, isNot(contains(goal)));
  });

  test('S-10 what the closed goal has got early is not free', () {
    final plan = _plan(
      withPayoutToConfirm(emptyFeed, _ids),
      deposits: [(SavingsTarget.goal(_id(99)), 70, payday)],
    );

    // Without it 457.50 are left, see AC-58.
    expect(plan.allocation(euros(3000))!.free, euros(387.5));
  });

  test('S-10 a payment that is paid is not open', () {
    final plan = _plan(
      withPayoutToConfirm(emptyFeed, _ids, open: true, isGymPaid: true),
    );

    expect(plan.openItems.first.ref.itemId, _ids.gift);
  });

  test('S-10 an expense of the new period leaves the line of the old one', () {
    Money on(LocalDate day) => _plan(
      withPayoutToConfirm(
        emptyFeed,
        _ids,
        expenses: [
          CoveredExpense(
            transactionId: _id(100),
            byLine: euros(120),
            byReserve: euros(0),
          ),
        ],
      ),
      deposits: [(SavingsTarget.cushion, 120, day)],
    ).toReserve;

    expect(on(LocalDate(2026, 12, 23)), euros(180));
    expect(on(payday), euros(300));
  });

  test('S-10 without a forecast of this payout nothing is promised', () {
    final none = _plan(
      withPayoutToConfirm(emptyFeed, _ids, hasForecast: false),
    );
    expect(none.allocation(euros(2500)), isNull);

    final other = _plan(
      withPayoutToConfirm(emptyFeed, _ids),
      expected: LocalDate(2027, 1, 24),
    );
    expect(other.allocation(euros(2500)), isNull);
  });
}
