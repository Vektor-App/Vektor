import 'package:vektor_core/vektor_core.dart';
import 'package:vektor_server/src/auth/auth_service.dart';
import 'package:vektor_server/src/auth/password_hasher.dart';
import 'package:vektor_server/src/commands/handler_registry.dart';
import 'package:vektor_server/src/engine/feed_builder.dart';
import 'package:vektor_server/src/engine/state_loader.dart';
import 'package:vektor_server/src/engine/time_zone.dart';
import 'package:vektor_server/src/ids.dart';
import 'package:vektor_server/src/store/auth_store.dart';
import 'package:vektor_server/src/store/command_store.dart';
import 'package:vektor_server/src/store/db.dart';
import 'package:vektor_server/src/store/ledger_store.dart';
import 'package:vektor_server/src/store/rev_notifier.dart';
import 'package:vektor_server/src/store/scoped_db.dart';
import 'package:vektor_server/src/store/sync_store.dart';

/// The user whose history is ready, and how long the feed takes.
typedef MadeHistory = ({
  String login,
  String temporaryPassword,
  int transactions,

  /// Milliseconds, in the middle of 9 times: the rows out of the database, and
  /// the feed with them.
  int load,
  int feed,

  /// Of one more expense.
  int entry,
});

/// Fills the database, where the tables are, with a made-up user who has used the app
/// for [years] years: every month a payout and [perMonth] expenses (the load of
/// the spec), payments, contributions, goals that are paid out and changes of
/// the plan. It goes through the handlers of the server, only the everyday
/// expenses are written by its store function: a handler reads the whole history
/// for each. The last period is open.
Future<MadeHistory> makeHistory(
  String databaseUrl, {
  int years = 5,
  int perMonth = 300,
  void Function(String line)? onProgress,
}) async {
  final db = Db(databaseUrl);

  try {
    return await _make(db, years, perMonth, onProgress);
  } finally {
    await db.close();
  }
}

Future<MadeHistory> _make(
  Db db,
  int years,
  int perMonth,
  void Function(String line)? onProgress,
) async {
  final random = SecureRandomSource();
  final revs = RevNotifier();
  final login = 'history-${random.uuid().substring(0, 8)}';
  final password = await AuthService(
    AuthStore(db, revs),
    PasswordHasher(random),
    const SystemClock(),
    random,
  ).createUser(login);
  final [[id as String]] = await db.transaction(
    (tx) => tx.execute(
      r'SELECT id::text FROM users WHERE login = $1',
      parameters: [login],
    ),
  );
  final history = _History(
    CommandStore(db, revs),
    UserId(id),
    random,
    const SystemClock().now(),
  );
  await history.make(years, perMonth, onProgress);
  final now = const SystemClock().now();
  final entry = await _median(history.enter);

  return SyncStore(db).snapshot(UserId(id), (db) async {
    return (
      login: login,
      temporaryPassword: password,
      transactions: history.transactions,
      entry: entry,
      load: await _median(() => StateLoader.load(db)),
      // A new one each time: it keeps the last feeds.
      feed: await _median(() => FeedBuilder().feedFor(db, now)),
    );
  });
}

Future<int> _median(Future<Object?> Function() run) async {
  final took = <int>[];

  for (var i = 0; i < 9; i++) {
    final watch = Stopwatch()..start();
    await run();
    took.add(watch.elapsedMilliseconds);
  }

  return (took..sort())[4];
}

class _HistoryClock implements Clock {
  _HistoryClock(this._now);

  DateTime _now;

  @override
  DateTime now() => _now;
}

class _History {
  _History(this._store, this._user, this._random, this._end)
    : _clock = _HistoryClock(_end) {
    _handlers = HandlerRegistry(_clock, _random);
  }

  static final _eur = currencies['EUR']!;
  static const _payday = 15;
  static final _timeZone = TimeZone('Europe/Berlin');

  final CommandStore _store;
  final UserId _user;
  final RandomSource _random;

  /// Now: nothing is later.
  final DateTime _end;
  final _HistoryClock _clock;
  late final HandlerRegistry _handlers;
  var transactions = 0;
  late final String card;

  Money _euros(num amount) => Money((amount * 100).round(), _eur);

  LocalDate _day(DateTime moment) =>
      LocalDate(moment.year, moment.month, moment.day);

  CommandId _id() => CommandId.random(_random);

  Future<void> make(
    int years,
    int perMonth,
    void Function(String line)? onProgress,
  ) async {
    // At noon in UTC the day is the same in Berlin.
    final last = DateTime.utc(
      _end.year,
      _end.month - (_end.day > _payday ? 0 : 1),
      _payday,
      12,
    );
    final months = years * 12;
    _clock._now = DateTime.utc(last.year, last.month - months, 1, 12);
    late String savings, laptop, trip, everyday;
    final payments = <(String id, int day, num amount)>[];

    await _transaction((run, _) async {
      await run(
        UpdateSettings(
          _id(),
          language: Language.en,
          primaryCurrency: _eur,
          timeZone: 'Europe/Berlin',
          thresholds: Thresholds(primary: _euros(500)),
        ),
      );
      Future<String> account(
        String name,
        AccountType type,
        num balance,
      ) async => _idIn(
        await run(
          CreateAccount(
            _id(),
            name: name,
            type: type,
            currencyRole: CurrencyRole.primary,
            balance: _euros(balance),
          ),
        ),
        'accountId',
      );
      Future<String> plan(PlanItemData data) async => _idIn(
        await run(
          AddPlanItem(_id(), data: data, effectiveFrom: _day(_clock.now())),
        ),
        'itemId',
      );
      card = await account('Card', AccountType.everyday, 1500);
      await account('Cash', AccountType.everyday, 100);
      savings = await account('Savings', AccountType.savings, 0);
      await plan(IncomeSchedule(day: _payday, accountId: card));
      await plan(
        ExpectedIncome(
          usual: IncomeAmount(_euros(3000)),
          cautious: IncomeAmount(_euros(2800)),
        ),
      );

      for (final (name, day, amount) in [
        ('Rent', 20, 780),
        ('Internet', 5, 24),
        ('Phone', 10, 20),
      ]) {
        payments.add((
          await plan(
            MandatoryPayment(
              name: name,
              amount: _euros(amount),
              frequency: EveryPeriod(day),
              accountId: card,
            ),
          ),
          day,
          amount,
        ));
      }
      everyday = await plan(EverydaySpending(_euros(1300)));
      await plan(PeopleLine(_euros(200)));

      for (final month in [3, 7, 12]) {
        await plan(
          YearlyEvent(
            name: 'Event of month $month',
            amount: _euros(150),
            date: LocalDate(_clock.now().year, month, 9),
            repeats: true,
          ),
        );
      }
      await plan(
        Cushion(
          accountId: savings,
          size: _euros(6000),
          contribution: _euros(100),
        ),
      );
      Future<String> goal(String name) => plan(
        Goal(
          name: name,
          accountId: savings,
          kind: GoalKind.asap,
          target: _euros(20000),
          contribution: _euros(100),
        ),
      );
      laptop = await goal('Laptop');
      trip = await goal('Trip');
      await run(UpdateSettings(_id(), setupStep: SetupStep.done));
    });

    for (var i = 0; i <= months; i++) {
      final start = DateTime.utc(
        last.year,
        last.month - months + i,
        _payday,
        12,
      );
      final next = DateTime.utc(start.year, start.month + 1, _payday, 12);
      final watch = Stopwatch()..start();

      await _transaction((run, db) async {
        Future<String> record(
          String account,
          num amount, [
          EntryIntent intent = EntryIntent.everyday,
        ]) async {
          transactions++;

          return _idIn(
            await run(
              RecordTransaction(
                _id(),
                accountId: account,
                amount: _euros(amount),
                occurredAt: _clock.now(),
                intent: intent,
              ),
            ),
            'transactionId',
          );
        }

        _clock._now = start;
        final salary = await record(card, 3000, EntryIntent.review);
        await run(
          ConfirmPayout(
            _id(),
            expectedDate: _day(start),
            actualDate: _day(start),
            amount: _euros(3000),
            transactionId: salary,
            closingMarks: const [],
          ),
        );

        if (i > 0 && i % 12 == 0) {
          await run(
            RevisePlanItem(
              _id(),
              itemId: everyday,
              data: EverydaySpending(_euros(1300 + i)),
              effectiveFrom: _day(start),
              reason: 'Prices went up',
            ),
          );
        }

        // One transfer for all the contributions.
        for (final target in [
          SavingsTarget.cushion,
          SavingsTarget.goal(laptop),
          SavingsTarget.goal(trip),
        ]) {
          _clock._now = _clock._now.add(const Duration(minutes: 1));
          final debit = await record(card, -100, EntryIntent.review);
          await run(
            Assign(
              _id(),
              transactionId: debit,
              assignment: ToSavings([Split(target, _euros(100))]),
            ),
          );
        }

        if (i % 6 == 5) {
          _clock._now = _clock._now.add(const Duration(minutes: 1));
          final spent = await record(savings, -300, EntryIntent.review);
          await run(
            Assign(
              _id(),
              transactionId: spent,
              assignment: i.isOdd && i % 4 == 1
                  ? const FromCushion('A repair')
                  : FromGoal(laptop),
            ),
          );
        }

        final step = next.difference(start) ~/ (perMonth + 1);
        final due = [
          for (final (id, day, amount) in payments)
            (
              id,
              DateTime.utc(
                start.year,
                start.month + (day < _payday ? 1 : 0),
                day,
                12,
              ),
              amount,
            ),
        ];

        for (var n = 1; n <= perMonth; n++) {
          final at = start.add(step * n);
          if (at.isAfter(_end)) break;

          for (final payment in [...due]) {
            final (id, day, amount) = payment;
            if (at.isBefore(day)) continue;

            due.remove(payment);
            _clock._now = day;
            final paid = await record(card, -amount, EntryIntent.review);
            await run(
              MarkPayment(
                _id(),
                itemId: id,
                occurrence: _day(day),
                mark: PaymentMark.paid,
                transactionId: paid,
              ),
            );
          }

          _clock._now = at;
          transactions++;
          await insertTransaction(
            db,
            id: _random.uuid(),
            accountId: card,
            amount: -100 - n * 7 % 660,
            occurredAt: at,
            occurredOn: '${_timeZone.dateOf(at)}',
            source: BalanceSource.manual.name,
            kind: 'everyday',
          );
        }
      });
      onProgress?.call(
        '${_day(start)}: $transactions transactions, '
        '${watch.elapsedMilliseconds} ms',
      );
    }
  }

  /// One more expense as the server records it.
  Future<void> enter() {
    _clock._now = const SystemClock().now();

    return _transaction((run, _) async {
      await run(
        RecordTransaction(
          _id(),
          accountId: card,
          amount: _euros(-1),
          occurredAt: _clock.now(),
          intent: EntryIntent.everyday,
        ),
      );
    });
  }

  String _idIn(Object? result, String name) => (result! as Map)[name] as String;

  Future<void> _transaction(
    Future<void> Function(
      Future<Object?> Function(Command command) run,
      ScopedDb db,
    )
    body,
  ) => _store.transaction(
    _user,
    (ScopedDb db) =>
        body((command) => _handlers.of(command).handle(db, command), db),
    ip: null,
  );
}
