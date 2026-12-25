import 'package:test/test.dart';
import 'package:vektor_app/src/local/account_transaction.dart';
import 'package:vektor_app/src/local/savings_event.dart';
import 'package:vektor_app/src/local/time_zone.dart';
import 'package:vektor_app/src/local/transfer.dart';
import 'package:vektor_core/vektor_core.dart';

const _goal = SavingsTarget.goal('3f2504e0-4f89-41d3-9a0c-0305e82c3301');

var _count = 0;

SavingsEvent _event(
  int amount,
  String day, {
  String? of,
  bool isOpening = false,
  SavingsTarget target = _goal,
  String? reason,
}) => (
  id: '${_count++}',
  target: target,
  isOpening: isOpening,
  isCancel: of != null && amount > 0,
  amount: amount,
  was: 0,
  became: 0,
  reason: reason,
  recoveryDate: null,
  transactionId: of,
  at: DateTime.parse('${day}T12:00:00Z'),
);

Transfer _transfer(String debitId, Assignment assignment) => (
  debitId: debitId,
  creditId: null,
  otherAccountId: null,
  assignment: assignment,
  isByRule: false,
);

void main() {
  setUpAll(loadTimeZones);

  int available(
    String day, {
    required int now,
    List<SavingsEvent> events = const [],
    List<Transfer> transfers = const [],
    Map<String, AccountTransaction> transactions = const {},
    SavingsEvent? own,
  }) => availableFor(
    LocalDate.parse(day),
    _goal,
    now: now,
    own: own,
    events: events,
    transfers: transfers,
    transactions: transactions,
    timeZone: 'Europe/Berlin',
  );

  test('a cancelled spend does not count, the same one made again does', () {
    final first = _event(-100, '2026-12-20', of: 'a');
    final cancel = _event(100, '2026-12-22', of: 'a');
    final other = _event(-70, '2026-12-21', of: 'b');

    expect(takenOf([first, cancel, other], const []), [other]);
    final again = _event(-100, '2026-12-20', of: 'a');
    expect(takenOf([first, cancel, again, other], const []), [again, other]);
    expect(
      available(
        '2026-12-20',
        now: 0,
        own: again,
        events: [
          _event(100, '2026-12-01', isOpening: true),
          first,
          cancel,
          again,
        ],
      ),
      100,
    );
    expect(
      available(
        '2026-12-20',
        now: 900,
        events: [
          _event(150, '2026-12-01', isOpening: true),
          first,
          cancel,
          again,
        ],
      ),
      50,
    );
  });

  test('of two reasons the one that is said now is left', () {
    final old = _event(-100, '2026-12-20', of: 'a', reason: 'Old');
    final now = _event(-100, '2026-12-20', of: 'a', reason: 'New');
    final cancel = _event(100, '2026-12-22', of: 'a');
    final transfers = [_transfer('a', const FromCushion('New'))];

    expect(takenOf([old, cancel, now], transfers), [now]);
    expect(takenOf([now, cancel, old], transfers), [now]);
  });

  test('one that took nothing counts only while it is said', () {
    final none = _event(0, '2026-12-20', of: 'a');

    expect(takenOf([none], const []), isEmpty);
    expect(takenOf([none], [_transfer('a', const LargeOther())]), isEmpty);
    expect(takenOf([none], [_transfer('a', FromGoal(_goal.itemId!))]), [none]);
  });

  test('of two that took nothing the one that is said now is left', () {
    SavingsEvent event(int amount, String reason) => _event(
      amount,
      '2026-12-20',
      of: 'a',
      target: SavingsTarget.cushion,
      reason: reason,
    );
    final old = event(0, 'Old');
    final now = event(0, 'New');
    final again = event(0, 'New');
    final some = event(-40, 'New');
    final transfers = [_transfer('a', const FromCushion('New'))];

    expect(takenOf([old, now], transfers), [now]);
    expect(takenOf([now, old], transfers), [now]);
    // The reason was changed and changed back.
    expect(takenOf([now, old, again], transfers), [now]);
    // It is there meanwhile.
    expect(takenOf([old, some], transfers), [some]);
    final none = _event(0, '2026-12-20', of: 'b');
    final spend = _event(-40, '2026-12-20', of: 'b');
    expect(takenOf([none, spend], [_transfer('b', FromGoal(_goal.itemId!))]), [
      spend,
    ]);
  });

  test('not more than on the day and not more than now', () {
    final opening = _event(500, '2026-12-23', isOpening: true);
    final spend = _event(-400, '2026-12-22', of: 'a');
    final events = [opening, spend];

    // The opening amount was always there.
    expect(available('2026-12-20', now: 100, events: events), 100);
    expect(available('2026-12-20', now: 900, events: events), 500);
    expect(available('2026-12-22', now: 900, events: events), 100);
    // Its own money is back.
    expect(available('2026-12-22', now: 100, events: events, own: spend), 500);
  });

  test('a cancelled spend was never there', () {
    final events = [
      _event(500, '2026-12-01', isOpening: true),
      _event(-400, '2026-12-20', of: 'a'),
      _event(400, '2026-12-24', of: 'a'),
    ];

    expect(available('2026-12-21', now: 500, events: events), 500);
  });

  test('a transfer counts from its day, in the time zone of the user', () {
    final eur = currencies['EUR']!;
    AccountTransaction on(String day) => AccountTransaction(
      id: 'a',
      accountId: 'pillow',
      minor: 300,
      occurredOn: LocalDate.parse(day),
      occurredAt: null,
      source: BalanceSource.statement,
      kind: TransactionKind.everyday,
      assignment: null,
      merchant: null,
      isHold: false,
      transferId: 't',
      isMerged: false,
    );
    final transfers = [
      _transfer('a', ToSavings([Split(_goal, Money(300, eur))])),
    ];

    for (final (day, expected) in [('2026-12-22', 0), ('2026-12-23', 300)]) {
      expect(
        available(
          day,
          now: 300,
          transfers: transfers,
          transactions: {'a': on('2026-12-23')},
        ),
        expected,
        reason: day,
      );
    }

    // A move after midnight in Berlin.
    final SavingsEvent moved = (
      id: 'moved',
      target: _goal,
      isOpening: false,
      isCancel: false,
      amount: 200,
      was: 0,
      became: 200,
      reason: null,
      recoveryDate: null,
      transactionId: null,
      at: DateTime.utc(2026, 12, 22, 23, 30),
    );
    expect(available('2026-12-22', now: 200, events: [moved]), 0);
    expect(available('2026-12-23', now: 200, events: [moved]), 200);
  });
}
