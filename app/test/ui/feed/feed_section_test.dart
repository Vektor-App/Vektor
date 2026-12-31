import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vektor_app/src/ui/accounts/account_form_screen.dart';
import 'package:vektor_app/src/ui/accounts/account_list.dart';
import 'package:vektor_app/src/ui/accounts/accounts_screen.dart';
import 'package:vektor_app/src/ui/feed/breakdown_screen.dart';
import 'package:vektor_app/src/ui/feed/can_spend.dart';
import 'package:vektor_app/src/ui/feed/can_spend_block.dart';
import 'package:vektor_app/src/ui/main_screen.dart';
import 'package:vektor_app/src/ui/sun_block.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../support/app_harness.dart';
import '../../support/broken_words.dart';
import '../../support/contrast.dart';
import '../../support/fake_server.dart';

final _eur = currencies['EUR']!;
const _payment = '3f2504e0-4f89-41d3-9a0c-0305e82c3301';

/// The feed of the server with an account of 1,684.20 and a payment of 64 on
/// January 5: 1,620.20 until the payout. Today is December 24.
FeedView _withPayout(
  FeedView feed, {
  LocalDate? payout,
  PeriodKind kind = PeriodKind.regular,
  bool delayed = false,
  DateTime? balanceAsOf,
  int reviewCount = 0,
  int paid = 6400,
  List<BalanceView>? balances,
}) => FeedView(
  rev: feed.rev,
  computedFor: feed.computedFor,
  current: CurrentPeriodView(
    kind: kind,
    start: LocalDate(2026, 12, 15),
    balances: balances ?? feed.current.balances,
    reviewCount: reviewCount,
  ),
  canSpend: canSpendOf(
    [
      ...feed.canSpend.terms,
      CanSpendTerm(
        kind: CanSpendTermKind.payments,
        amount: Money(0, _eur),
        items: [
          CanSpendItem(
            id: _payment,
            amount: Money(-paid, _eur),
            occurrence: LocalDate(2027, 1, 5),
          ),
        ],
      ),
    ],
    payout: payout ?? LocalDate(2027, 1, 15),
    delayed: delayed,
    balanceAsOf: balanceAsOf,
  ),
);

void main() {
  Future<void> openFeed(
    AppHarness app, {
    FeedView Function(FeedView feed)? edit = _withPayout,
  }) async {
    app.server
      ..addAccount('Card', minor: 168420)
      ..editFeed = edit;
    await app.show();
    await app.signIn();
    await app.waitFor(find.byType(AccountRow));
  }

  /// What the server sends next.
  Future<void> change(
    AppHarness app,
    FeedView Function(FeedView feed) edit,
    Finder shown,
  ) async {
    app.server
      ..editFeed = edit
      ..change();
    await app.waitFor(shown);
  }

  double sizeOf(WidgetTester tester, String text) =>
      tester.widget<Text>(find.text(text)).style!.fontSize!;

  testApp('S-3b no accounts, or no income yet', (tester, app) async {
    await app.show();
    await app.signIn();
    await app.waitFor(find.text('Add an account and the current balance'));
    expect(find.byType(FilledButton), findsOneWidget);
    expect(find.textContaining('0.00'), findsNothing);
    await app.submit();
    await app.waitFor(find.byType(AccountFormScreen));
    await app.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();

    app.server
      ..addAccount('Card', minor: 168420)
      ..addAccount('Pillow', type: 'savings', minor: 370000)
      ..change();
    await app.waitFor(find.text('Set up payouts to see the forecast'));

    // On the everyday accounts only: in "can spend" and at the account.
    expect(find.text('You can spend'), findsOneWidget);
    expect(find.text('1,684.20'), findsNWidgets(2));
    expect(find.text('In everyday accounts'), findsOneWidget);
    expect(find.text('3,700.00'), findsOneWidget);
    expect(find.textContaining('per day'), findsNothing);
    expect(find.text('Add an account and the current balance'), findsNothing);

    // Nor does the breakdown speak of a payout.
    await app.tap(find.text('What it is made of'));
    await app.waitFor(find.byType(BreakdownScreen));
    await app.settle();
    // Without the module of debts nothing is left out.
    expect(find.text('Not counted here'), findsNothing);
    expect(find.textContaining('payout'), findsNothing);
    app.server
      ..settings['modules'] = ['debts']
      ..change();
    await app.waitFor(find.text('Money that others owe you.'));
    expect(find.textContaining('payout'), findsNothing);
  });

  testApp('until the feed is read it says that it is loading', (
    tester,
    app,
  ) async {
    app.server.addAccount('Card', minor: 168420);
    await app.show();
    await app.signIn();
    await app.waitUntil(() => find.byType(MainScreen).evaluate().isNotEmpty);

    expect(find.text('Loading your data'), findsOneWidget);
    await app.waitUntil(() {
      // The accounts are read before the feed.
      expect(find.text('The numbers cannot be calculated'), findsNothing);
      expect(find.text('Add an account and the current balance'), findsNothing);

      return find.byType(AccountRow).evaluate().isNotEmpty;
    });
    expect(find.text('Loading your data'), findsNothing);
  });

  testApp('"per day" is the large number, "until payout" is under it', (
    tester,
    app,
  ) async {
    await openFeed(app);

    // 1,620.20 / 22, rounded down.
    expect(find.text('73.64'), findsOneWidget);
    expect(find.text('per day,\n22 days left'), findsOneWidget);
    expect(find.text('1,620.20 until payout'), findsOneWidget);
    expect(find.text('Dec 15 – Jan 14, 2027'), findsOneWidget);
    expect(sizeOf(tester, '73.64'), greaterThan(40));
    expect(
      tester.getTopLeft(find.text('1,620.20 until payout')).dy,
      greaterThan(tester.getBottomLeft(find.text('73.64')).dy),
    );
  });

  testApp('the first period says so', (tester, app) async {
    await openFeed(
      app,
      edit: (feed) => _withPayout(feed, kind: PeriodKind.initial),
    );

    expect(find.text('From Dec 15 to the first payout'), findsOneWidget);
    expect(find.text('The first payout starts the plan'), findsOneWidget);
    await app.tap(find.text('What it is made of'));
    await app.waitFor(find.byType(BreakdownScreen));
    expect(find.text('73.64 per day, first payout in 22 days'), findsOneWidget);
  });

  testApp('a negative number is shown in red with its terms', (
    tester,
    app,
  ) async {
    await openFeed(app, edit: (feed) => _withPayout(feed, paid: 200000));

    final number = tester.widget<Text>(find.text('-315.80'));
    final context = tester.element(find.byType(MainScreen));
    expect(number.style!.color, Theme.of(context).colorScheme.error);
    expect(number.style!.fontSize, greaterThan(40));
    expect(find.text('until payout, -14.36 per day'), findsOneWidget);
    expect(find.text('Everyday accounts'), findsOneWidget);
    expect(find.text('Unpaid payments'), findsOneWidget);
    expect(find.text('-2,000.00'), findsOneWidget);
  });

  testApp('a delayed payout and the day of the payout have no "per day"', (
    tester,
    app,
  ) async {
    await openFeed(
      app,
      edit: (feed) => _withPayout(feed, payout: LocalDate(2026, 12, 24)),
    );
    expect(find.text('You can spend'), findsOneWidget);
    expect(find.text('Payout delayed'), findsNothing);
    expect(find.textContaining('Today is the payday'), findsOneWidget);
    expect(find.text('1,620.20'), findsOneWidget);
    expect(find.text('until payout'), findsOneWidget);
    expect(find.textContaining('per day'), findsNothing);

    await change(
      app,
      (feed) =>
          _withPayout(feed, payout: LocalDate(2026, 12, 22), delayed: true),
      find.text('Payout delayed'),
    );
    expect(find.text('Expected on Dec 22, today is Dec 24'), findsOneWidget);
    expect(find.text('1,620.20'), findsOneWidget);
    expect(find.text('until payout'), findsOneWidget);
    expect(find.textContaining('per day'), findsNothing);
    expect(find.textContaining('Today is the payday'), findsNothing);
  });

  testApp('without a connection: how old the data is, and the days go on', (
    tester,
    app,
  ) async {
    await openFeed(
      app,
      edit: (feed) => _withPayout(feed, payout: LocalDate(2026, 12, 26)),
    );
    expect(find.text('810.10'), findsOneWidget);
    expect(find.text('offline'), findsNothing);

    await app.goOffline();
    await app.waitFor(find.text('offline'));
    expect(find.text('Data as of today 13:00'), findsOneWidget);

    for (final (days, shown) in [
      // The last day before the payout.
      (1, 'per day,\n1 day left'),
      (1, 'Today is the payday'),
      (1, 'Payout delayed'),
    ]) {
      app.clock.advance(Duration(days: days));
      // The next try to reach the server.
      await app.act(() async {
        app.auth
          ..pause()
          ..resume();
      });
      await app.waitFor(find.textContaining(shown));
      expect(find.text('Data as of Dec 24, 13:00'), findsOneWidget);
    }
    expect(find.text('1,620.20'), findsOneWidget);

    await app.goOnline();
    await app.waitUntil(() => find.text('offline').evaluate().isEmpty);
  });

  testApp('a balance has its source, time, holds and the posted one', (
    tester,
    app,
  ) async {
    BalanceView balance(
      BalanceSource source,
      DateTime asOf, {
      int holds = 0,
      int? posted,
    }) => BalanceView(
      accountId: app.server.accounts.keys.single,
      available: Money(168420, _eur),
      posted: posted == null ? null : Money(posted, _eur),
      source: source,
      asOf: asOf,
      holds: Money(holds, _eur),
    );
    await openFeed(
      app,
      edit: (feed) => _withPayout(
        feed,
        balances: [
          balance(
            BalanceSource.notification,
            DateTime.utc(2026, 12, 24, 13, 20),
            holds: -3600,
            posted: 172020,
          ),
        ],
      ),
    );
    expect(
      find.text('notification, today 14:20\nhold 36.00\nposted 1,720.20'),
      findsOneWidget,
    );
    expect(find.text('1,684.20'), findsOneWidget);

    for (final (source, asOf, text) in [
      (
        BalanceSource.manual,
        DateTime.utc(2026, 12, 24, 8, 10),
        'by hand, today 09:10',
      ),
      // In Berlin it is already the next day.
      (
        BalanceSource.manual,
        DateTime.utc(2026, 12, 22, 23, 30),
        'by hand, Dec 23',
      ),
      // The last second of its day.
      (
        BalanceSource.statement,
        DateTime.utc(2026, 12, 24, 22, 59, 59),
        'statement, Dec 24',
      ),
      (
        BalanceSource.statement,
        DateTime.utc(2025, 11, 5, 22, 59, 59),
        'statement, Nov 5, 2025',
      ),
    ]) {
      await change(
        app,
        (feed) => _withPayout(feed, balances: [balance(source, asOf)]),
        find.text(text),
      );
    }
  });

  testApp('days and times are those of the account, not of the device', (
    tester,
    app,
  ) async {
    app.server
      ..settings['time_zone'] = 'Asia/Tokyo'
      ..addAccount('Card', minor: 168420)
      ..editFeed = (feed) => _withPayout(feed, payout: LocalDate(2026, 12, 25));
    // 12:00 there: still the day before the payout.
    app.clock.advance(const Duration(hours: -9));
    await app.show();
    await app.signIn();
    await app.waitFor(find.text('per day,\n1 day left'));

    // Midnight in Tokyo, 16:00 in Berlin.
    app.clock.advance(const Duration(hours: 12));
    app.server.change();
    await app.waitFor(find.textContaining('Today is the payday'));
    // 09:00 UTC on December 24.
    expect(find.text('by hand, Dec 24'), findsOneWidget);
  });

  testApp('a balance is old after 72 hours', (tester, app) async {
    // Entered at 09:00 UTC on December 24.
    app.clock.advance(const Duration(days: 2, hours: 21));
    await openFeed(app);
    expect(find.textContaining('updated'), findsNothing);
    expect(find.textContaining('By the balance'), findsNothing);

    app.clock.advance(const Duration(minutes: 1));
    await change(
      app,
      (feed) =>
          _withPayout(feed, balanceAsOf: feed.current.balances.single.asOf),
      find.text('By the balance as of Dec 24'),
    );
    expect(find.text('updated 3 days ago'), findsOneWidget);
    await app.tap(find.text('What it is made of'));
    await app.waitFor(find.byType(BreakdownScreen));
    expect(find.text('By the balance as of Dec 24'), findsOneWidget);
  });

  testApp('a balance that gets old without a connection marks the number', (
    tester,
    app,
  ) async {
    app.server
      ..addAccount('Pillow', type: 'savings', minor: 370000)
      ..addAccount('Cash');
    await openFeed(
      app,
      edit: (feed) => _withPayout(
        feed,
        balances: [
          for (final (index, BalanceView(:accountId, :available))
              in feed.current.balances.indexed)
            BalanceView(
              accountId: accountId,
              available: available,
              source: BalanceSource.manual,
              // The savings are older, but they are not in the number.
              asOf: DateTime.utc(2026, 12, const [23, 25, 24][index], 13),
              holds: Money(0, _eur),
            ),
        ],
      ),
    );
    await app.goOffline();
    await app.waitFor(find.text('offline'));

    /// The next try to reach the server draws again.
    Future<void> advance(Duration time, Finder shown) async {
      app.clock.advance(time);
      await app.act(() async {
        app.auth
          ..pause()
          ..resume();
      });
      await app.waitFor(shown);
    }

    // 72 hours, but for the savings.
    await advance(
      const Duration(days: 3, hours: 1),
      find.text('per day,\n19 days left'),
    );
    expect(find.textContaining('By the balance'), findsNothing);

    await advance(
      const Duration(minutes: 1),
      find.text('By the balance as of Dec 24'),
    );
    expect(find.text('updated 3 days ago'), findsOneWidget);
    expect(find.text('1,620.20 until payout'), findsOneWidget);

    // Both are old now, the older one counts.
    await advance(const Duration(days: 1), find.text('per day,\n18 days left'));
    expect(find.text('updated 3 days ago'), findsOneWidget);
    expect(find.text('By the balance as of Dec 24'), findsOneWidget);
    await app.tap(find.text('What it is made of'));
    await app.waitFor(find.byType(BreakdownScreen));
    expect(find.text('By the balance as of Dec 24'), findsOneWidget);
  });

  testApp('a payout that the server calls delayed is delayed on any day', (
    tester,
    app,
  ) async {
    // The device is behind the server.
    await openFeed(
      app,
      edit: (feed) =>
          _withPayout(feed, payout: LocalDate(2026, 12, 26), delayed: true),
    );

    expect(find.text('Payout delayed'), findsOneWidget);
    expect(find.text('until payout'), findsOneWidget);
    expect(find.textContaining('per day'), findsNothing);
  });

  testApp('a period of more than 62 days has no dots', (tester, app) async {
    final dots = find.descendant(
      of: find.byType(CanSpendBlock),
      matching: find.byWidgetPredicate(
        (widget) =>
            widget is Container &&
            widget.decoration is ShapeDecoration &&
            widget.constraints?.maxWidth == 9,
      ),
    );
    // From December 15.
    await openFeed(
      app,
      edit: (feed) => _withPayout(feed, payout: LocalDate(2027, 2, 15)),
    );
    expect(dots, findsNWidgets(62));

    await change(
      app,
      (feed) => _withPayout(feed, payout: LocalDate(2027, 2, 16)),
      find.text('per day,\n54 days left'),
    );
    expect(dots, findsNothing);
  });

  testApp('without a feed no old number is shown, but why and a way on', (
    tester,
    app,
  ) async {
    FeedView of700(FeedView feed) => _withPayout(feed, paid: 98420);
    await openFeed(app, edit: of700);
    expect(find.text('700.00 until payout'), findsOneWidget);

    Future<void> check() async {
      await app.waitFor(find.text('The numbers cannot be calculated'));
      expect(
        find.text(
          'The total is too large: one of the accounts probably has extra '
          'digits. Enter the right balance of that account.',
        ),
        findsOneWidget,
      );
      expect(find.textContaining(RegExp(r'\d')), findsNothing);
      expect(find.byType(SunBlock), findsNothing);
      expect(find.text('Loading your data'), findsNothing);
      expect(find.text('Add an account and the current balance'), findsNothing);
    }

    app.server
      ..hasFeed = false
      ..change();
    await check();
    await app.tap(find.text('Open the accounts'));
    await app.waitFor(find.byType(AccountsScreen));
    await app.waitFor(find.text('Card'));

    // After a restart without a connection too.
    await tester.pumpWidget(const SizedBox());
    final session = app.session;
    var isClosed = false;
    unawaited(
      session.engine
          .stop()
          .then((_) => session.db.close())
          .whenComplete(() => isClosed = true),
    );
    await app.waitUntil(() => isClosed);
    app.server.isOnline = false;
    app.restart();
    await app.show();
    await app.waitFor(find.text('The numbers cannot be calculated'));
    expect(find.textContaining('700'), findsNothing);
    expect(find.textContaining('1,684'), findsNothing);

    app.server
      ..isOnline = true
      ..hasFeed = true
      ..change();
    await app.waitFor(find.text('700.00 until payout'));
  });

  testApp('a feed that the app cannot read asks for an update', (
    tester,
    app,
  ) async {
    await openFeed(app);
    await app.tap(find.text('What it is made of'));
    await app.waitFor(find.byType(BreakdownScreen));
    app.server
      ..newerFeed = {'canSpend': 5}
      ..change();

    for (final screen in [BreakdownScreen, MainScreen]) {
      await app.waitFor(find.text('Update the app'));
      expect(find.byType(screen), findsOneWidget);
      expect(find.text('The numbers cannot be calculated'), findsNothing);
      expect(find.text('Open the accounts'), findsNothing);
      expect(find.textContaining(RegExp(r'\d')), findsNothing);
      if (screen == BreakdownScreen) await app.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
    }
  });

  testApp('what waits for the review is counted and leads there', (
    tester,
    app,
  ) async {
    await openFeed(app);
    expect(find.textContaining('to review'), findsNothing);
    await change(
      app,
      (feed) => _withPayout(feed, reviewCount: 1),
      find.text('1 thing to review'),
    );
    await change(
      app,
      (feed) => _withPayout(feed, reviewCount: 4),
      find.text('4 things to review'),
    );

    await app.tap(find.text('4 things to review'));

    expect(find.text('You can spend'), findsNothing);
    expect(find.text('Review'), findsNWidgets(2));
    await app.waitFor(find.text('Nothing to review'));
  });

  testApp('the breakdown has every term with its lines', (tester, app) async {
    app.server
      ..addAccount('Cash', minor: -1000)
      ..addAccount('Pillow', type: 'savings', minor: 370000);
    await openFeed(app);

    // The number leads there too (UC-8, step 4).
    await app.tap(find.text('73.19'));
    await app.waitFor(find.byType(BreakdownScreen));

    expect(find.text('73.19 per day, 22 days left'), findsOneWidget);
    expect(find.text('Until payout'), findsOneWidget);
    final lines = [
      ('Everyday accounts', '1,674.20'),
      ('Cash', '-10.00'),
      ('Card', '1,684.20'),
      ('Unpaid payments', '-64.00'),
      ('Mandatory payment', '64.00'),
    ];
    // Each amount is right after its label, beside or under it.
    final tops = [
      for (final (label, amount) in lines) ...[
        tester.getTopLeft(find.text(label)).dy,
        tester.getTopLeft(find.text(amount)).dy,
      ],
    ];
    expect(tops, [...tops]..sort());
    expect(find.text('1,610.20'), findsOneWidget);
    expect(find.text('Pillow'), findsNothing);
    expect(find.text('Not counted here'), findsOneWidget);

    // It follows the feed.
    await change(
      app,
      (feed) =>
          _withPayout(feed, payout: LocalDate(2026, 12, 22), delayed: true),
      find.text('Payout delayed, expected on Dec 22'),
    );
    expect(
      find.text('Payments from Dec 22 on belong to the next period'),
      findsOneWidget,
    );
    app.server
      ..hasFeed = false
      ..change();
    await app.waitFor(find.text('The numbers cannot be calculated'));
    expect(find.textContaining('.00'), findsNothing);
    await app.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.byType(BreakdownScreen), findsNothing);
  });

  testApp('the breakdown opens and closes with the keyboard', (
    tester,
    app,
  ) async {
    await openFeed(app);

    for (var i = 0; i < 20; i++) {
      if (Focus.of(tester.element(find.text('What it is made of')))
          .hasPrimaryFocus) {
        break;
      }
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
    }
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await app.waitFor(find.byType(BreakdownScreen));
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();

    expect(find.byType(BreakdownScreen), findsNothing);
  });

  testApp('a screen reader gets a number with what it is', (tester, app) async {
    final semantics = tester.ensureSemantics();
    await openFeed(app);

    expect(find.semantics.byLabel('73.64\nper day,\n22 days left'), findsOne);
    expect(
      find.semantics.byLabel('Card\nby hand, today 10:00\n1,684.20'),
      findsOne,
    );
    expect(
      tester.getSemantics(find.text('What it is made of')),
      isSemantics(isButton: true, hasTapAction: true),
    );
    semantics.dispose();
  });

  /// Every state of the feed and of its breakdown, with an account of [minor].
  Future<void> walk(
    WidgetTester tester,
    AppHarness app,
    Future<void> Function(String screen) check, {
    int minor = 99999999999999,
  }) async {
    final server = app.server
      ..addAccount('Повседневная карта с длинным названием', minor: minor)
      ..addAccount('Подушка', type: 'savings', minor: 370000);
    await app.signIn();
    await app.waitFor(find.byType(AccountRow));
    await check('no income');

    FeedView full(FeedView feed, {LocalDate? payout, int paid = 6400}) =>
        _withPayout(
          feed,
          payout: payout,
          kind: PeriodKind.initial,
          balanceAsOf: DateTime.utc(2026, 12, 20),
          reviewCount: 21,
          paid: paid,
          balances: [
            for (final BalanceView(:accountId, :available)
                in feed.current.balances)
              BalanceView(
                accountId: accountId,
                available: available,
                posted: available,
                source: BalanceSource.notification,
                asOf: DateTime.utc(2026, 12, 20),
                holds: Money(-123456789, _eur),
              ),
          ],
        );

    for (final (name, edit) in <(String, FeedView Function(FeedView))>[
      ('normal', full),
      ('negative', (feed) => full(feed, paid: 2 * minor + 1)),
      ('today', (feed) => full(feed, payout: LocalDate(2026, 12, 24))),
      ('delayed', (feed) => full(feed, payout: LocalDate(2026, 12, 22))),
    ]) {
      int rev() =>
          tester.widget<CanSpendBlock>(find.byType(CanSpendBlock)).feed.rev;
      final before = rev();
      server
        ..editFeed = edit
        ..change();
      await app.waitUntil(() => rev() > before);
      await tester.pumpAndSettle();
      await check(name);
      await app.tap(find.byIcon(Icons.chevron_right_rounded).first);
      await app.waitFor(find.byType(BreakdownScreen));
      await check('breakdown, $name');
      await app.tap(find.byIcon(Icons.chevron_left_rounded));
      await tester.pumpAndSettle();
    }

    server
      ..hasFeed = false
      ..change();
    await app.waitUntil(() => find.byType(AccountRow).evaluate().isEmpty);
    await app.goOffline();
    await tester.pumpAndSettle();
    await check('no feed');
  }

  // High enough for the whole feed: the contrast is checked of what is seen.
  // It is measured on the drawn letters, so not on those of the longest amounts:
  // in the wide test font they are too small to have a pixel of their colour.
  // The colours themselves are checked for small letters in theme_test.dart.
  for (final (name, language, size, textScale, brightness) in [
    ('a small phone', 'ru', const Size(320, 2400), 1.0, Brightness.light),
    ('a phone, dark', 'ru', const Size(390, 2400), 1.0, Brightness.dark),
    ('a large font', 'ru', const Size(390, 2400), 2.0, Brightness.light),
    ('a wide window', 'ru', const Size(1440, 900), 1.0, Brightness.light),
    ('a low window', 'ru', const Size(900, 360), 1.3, Brightness.dark),
    (
      'a small phone, a large font',
      'ru',
      const Size(320, 2400),
      2.0,
      Brightness.light,
    ),
    (
      'a small phone, Ukrainian',
      'uk',
      const Size(320, 2400),
      2.0,
      Brightness.light,
    ),
    (
      'a small phone, English',
      'en',
      const Size(320, 2400),
      2.0,
      Brightness.dark,
    ),
  ]) {
    testApp('the texts fit: $name', (tester, app) async {
      await app.show(
        locale: Locale(language),
        size: size,
        textScale: textScale,
        brightness: brightness,
      );

      // An overflow fails the test by itself.
      await walk(tester, app, (screen) async {
        final number = find.descendant(
          of: find.byType(MainNumber),
          matching: find.byType(Text),
        );
        if (number.evaluate().isNotEmpty) {
          final Rect(:left, :right) = tester.getRect(number);
          final block = tester.getRect(find.byType(SunBlock));
          expect(left, greaterThan(block.left), reason: screen);
          expect(right, lessThan(block.right), reason: screen);
        }
      });
    });

    // With the real letters below, see [expectContrast].
    if (language == 'uk') continue;

    testApp('the texts have contrast: $name', (tester, app) async {
      await app.show(
        locale: Locale(language),
        size: size,
        textScale: textScale,
        brightness: brightness,
      );

      await walk(tester, app, minor: 168420, (screen) async {
        await expectLater(
          tester,
          meetsGuideline(textContrastGuideline),
          reason: screen,
        );
      });
    });
  }

  for (final language in ['ru', 'uk']) {
    testApp('no word is broken on a small phone with a large font, $language', (
      tester,
      app,
    ) async {
      await loadNunito(tester);
      await app.show(
        locale: Locale(language),
        size: const Size(320, 2400),
        textScale: 2,
      );

      final broken = <String>{};
      await walk(tester, app, (screen) async {
        for (final word in brokenWords(tester)) {
          broken.add('$screen: $word');
        }
        await expectTextsReadable(tester, reason: screen);
      });

      expect(broken, isEmpty);
    });
  }

  testApp('every control has a name and a size to touch', (tester, app) async {
    final semantics = tester.ensureSemantics();
    await app.show(size: const Size(390, 2400));

    await walk(tester, app, (screen) async {
      await expectLater(
        tester,
        meetsGuideline(labeledTapTargetGuideline),
        reason: screen,
      );
      await expectLater(
        tester,
        meetsGuideline(iOSTapTargetGuideline),
        reason: screen,
      );
    });
    semantics.dispose();
  });
}
