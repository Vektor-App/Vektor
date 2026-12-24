import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vektor_app/src/ui/refusal_block.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../support/app_harness.dart';
import '../../support/broken_words.dart';
import '../../support/forecast.dart';

const _command = 'POST /v1/commands';
const _confirmed = 'The Internet payment is marked as paid';
const _expense = '1c6b1f0a-7d2e-4c3b-9a8f-0e1d2c3b4a59';

/// The payouts are on the 15th, the next one is on January 15. "Internet" is due
/// on January 5; while the payout of December 15 is late, "Rent" of December 30
/// belongs to the next period.
void main() {
  late String internet;
  final due = LocalDate(2027, 1, 5);
  final ahead = LocalDate(2026, 12, 30);

  /// The feed has the marks of the server.
  FeedView Function(FeedView feed) editOf(
    AppHarness app, {
    LocalDate? date,
    bool isMatched = false,
    bool isLate = false,
    PaymentMark mark = PaymentMark.unpaid,
    num canSpend = 980.2,
    num amount = 24,
  }) => (feed) {
    final occurrence = date ?? (isLate ? ahead : due);
    final marked = app.server.paymentMarks['$internet $occurrence'];
    final now = marked?.mark ?? mark;

    return withPayments(
      withForecast(feed, delayed: isLate, canSpend: canSpend, everydayLeft: 0),
      [
        PaymentView(
          itemId: internet,
          occurrence: occurrence,
          amount: euros(amount),
          mark: now,
          transactionId: marked?.transactionId,
        ),
      ],
      suggestions: [
        if (isMatched && now == PaymentMark.unpaid)
          PaymentMatch(
            itemId: internet,
            occurrence: occurrence,
            transactionId: _expense,
          ),
      ],
    );
  };

  Future<void> open(
    AppHarness app, {
    LocalDate? date,
    bool isMatched = false,
    bool isLate = false,
    PaymentMark mark = PaymentMark.unpaid,
    num canSpend = 980.2,
    num amount = 24,
    String name = 'Internet',
    Locale locale = const Locale('en'),
    Size size = const Size(390, 844),
    double textScale = 1,
  }) async {
    final card = app.server.addAccount('Card', minor: 98020);
    MandatoryPayment payment(String name) => MandatoryPayment(
      name: name,
      amount: euros(amount),
      frequency: const EveryPeriod(5),
      accountId: card,
    );
    internet = app.server.addPlanVersion(payment(name));
    // The name of a payment is that of its day.
    app.server.addPlanVersion(
      payment('Fibre'),
      from: '2027-02-01',
      itemId: internet,
    );
    app.server.editFeed = editOf(
      app,
      date: date,
      isMatched: isMatched,
      isLate: isLate,
      mark: mark,
      canSpend: canSpend,
      amount: amount,
    );
    await app.show(locale: locale, size: size, textScale: textScale);
    await app.signIn();
  }

  /// From the plan.
  Future<void> openPayment(AppHarness app) async {
    await app.tap(find.byIcon(Icons.article_outlined));
    await app.waitFor(find.text('Payments of this period'));
    await app.tap(find.text('Internet').first);
    await app.waitFor(find.textContaining('Mandatory payment, '));
  }

  Map<String, Object?> payload(AppHarness app) =>
      app.server.applied.last['payload']! as Map<String, Object?>;

  testApp('S-5 an unpaid payment lowers "can spend", a paid one does not', (
    tester,
    app,
  ) async {
    await open(app);
    await app.waitFor(find.text('43.46'));
    await app.tap(find.text('What it is made of').first);
    await app.waitFor(find.text('Unpaid payments'));
    expect(find.text('Internet'), findsOneWidget);
    expect(find.text('Jan 5, 2027'), findsOneWidget);

    await app.tap(find.text('Internet'));
    await app.waitFor(find.text('Mandatory payment, Jan 5, 2027'));
    expect(find.text('Not paid yet'), findsOneWidget);
    expect(find.text('24.00'), findsOneWidget);
    await app.tap(find.text('Mark as paid'));

    // Back at the breakdown, without the payment.
    await app.waitFor(find.text('What it is made of'));
    expect(find.text('Unpaid payments'), findsNothing);
    expect(find.text('980.20'), findsAtLeastNWidgets(1));
    expect(payload(app), {
      'itemId': internet,
      'occurrence': '2027-01-05',
      'mark': 'paid',
    });
  });

  testApp('S-5a a transaction that looks right is confirmed with one tap', (
    tester,
    app,
  ) async {
    await open(app, isMatched: true);
    await app.waitFor(find.text('Is this the Internet payment?'));
    expect(find.text('Expense on Card'), findsOneWidget);
    expect(find.text('The plan has 24.00 on Jan 5, 2027.'), findsOneWidget);
    // It is only an offer.
    expect(find.text('43.46'), findsOneWidget);

    await app.tap(find.text('Yes, paid'));
    await app.waitFor(find.text('44.55'));
    expect(find.text('Is this the Internet payment?'), findsNothing);
    expect(find.text(_confirmed), findsOneWidget);
    expect(payload(app), {
      'itemId': internet,
      'occurrence': '2027-01-05',
      'mark': 'paid',
      'transactionId': _expense,
    });
  });

  testApp('a confirmation is undone where the offer was', (tester, app) async {
    final semantics = tester.ensureSemantics();
    await open(app, isMatched: true);
    await app.waitFor(find.text('Yes, paid'));
    await app.tap(find.text('Yes, paid'));
    await app.waitFor(find.text(_confirmed));
    expect(
      find.semantics.byPredicate(
        (node) =>
            node.label.contains(_confirmed) &&
            node.getSemanticsData().flagsCollection.isLiveRegion,
      ),
      findsOne,
    );

    // It is still there after a look at the plan.
    await app.tap(find.byIcon(Icons.article_outlined));
    await app.waitFor(find.text('Jan 5, 2027 · Paid'));
    await app.tap(find.byIcon(Icons.notes_rounded));
    await app.waitFor(find.text(_confirmed));

    await app.tap(find.text('Undo'));
    await app.waitFor(find.text('Is this the Internet payment?'));
    expect(find.text(_confirmed), findsNothing);
    expect(find.text('43.46'), findsOneWidget);
    expect(payload(app), {
      'itemId': internet,
      'occurrence': '2027-01-05',
      'mark': 'unpaid',
    });
    semantics.dispose();
  });

  testApp('on a small phone the confirmation and its undo are in view', (
    tester,
    app,
  ) async {
    await open(app, isMatched: true, size: const Size(320, 568), textScale: 2);
    await app.waitFor(find.text('Yes, paid'));
    await app.tap(find.text('Yes, paid'));
    await app.waitFor(find.text(_confirmed));
    await tester.pumpAndSettle();

    expect(tester.getTopLeft(find.text(_confirmed)).dy, greaterThan(0));
    expect(find.text('Undo').hitTestable(), findsOneWidget);
  });

  testApp('a refused and a lost undo are seen at the confirmation', (
    tester,
    app,
  ) async {
    await open(app, isMatched: true);
    await app.waitFor(find.text('Yes, paid'));
    await app.tap(find.text('Yes, paid'));
    // The confirmation has ended too.
    await app.waitFor(
      find.byWidgetPredicate(
        (widget) =>
            widget is TextButton &&
            widget.enabled &&
            widget.child is Text &&
            (widget.child! as Text).data == 'Undo',
      ),
    );

    app.server.commandRefusal = ('closedPeriodsNotRewritten', const {});
    await app.tap(find.text('Undo'));
    await app.waitFor(find.byType(RefusalBlock));
    expect(find.text(_confirmed), findsOneWidget);

    app.server
      ..commandRefusal = null
      ..losesSync = true
      ..losesAnswerTo = _command;
    await app.tap(find.text('Undo'));
    await app.waitFor(find.text('Server unavailable'));
    expect(find.text(_confirmed), findsOneWidget);

    app.server
      ..losesSync = false
      ..wake();
    // It was applied.
    await app.waitFor(find.text('Is this the Internet payment?'));
    expect(find.text(_confirmed), findsNothing);
    expect(find.text('Server unavailable'), findsNothing);
  });

  for (final (reason, leave) in <(String, Future<void> Function(AppHarness))>[
    (
      'the user leaves the app',
      (app) => app.act(() async {
        app.auth
          ..pause()
          ..resume();
      }),
    ),
    (
      'something is entered',
      (app) => app.act(
        () => app.session.data.record(
          RecordTransaction(
            app.session.data.newCommandId(),
            accountId: app.server.accounts.keys.first,
            amount: euros(-10),
            occurredAt: app.clock.now(),
            intent: EntryIntent.everyday,
          ),
        ),
      ),
    ),
    (
      'something else is changed',
      (app) async {
        await app.tap(find.byIcon(Icons.article_outlined));
        await app.waitFor(find.textContaining('not set'));
        await app.tap(find.textContaining('not set'));
        await app.waitFor(find.text('For each period'));
        await app.tester.enterText(app.field('For each period'), '900');
        await app.tester.pump();
        await app.submit();
        await app.waitFor(find.text('900.00'));
        await app.tap(find.byIcon(Icons.notes_rounded));
        await app.waitFor(find.text('You can spend'));
      },
    ),
  ]) {
    testApp('the confirmation is over when $reason', (tester, app) async {
      await open(app, isMatched: true);
      await app.waitFor(find.text('Yes, paid'));
      await app.tap(find.text('Yes, paid'));
      await app.waitFor(find.text(_confirmed));

      await leave(app);
      await app.waitUntil(() => find.text(_confirmed).evaluate().isEmpty);
    });
  }

  testApp('of two offers the first is confirmed, and stays first', (
    tester,
    app,
  ) async {
    final card = app.server.addAccount('Card', minor: 98020);
    final items = [
      for (final name in ['Internet', 'Rent'])
        app.server.addPlanVersion(
          MandatoryPayment(
            name: name,
            amount: euros(24),
            frequency: const EveryPeriod(5),
            accountId: card,
          ),
        ),
    ];
    const other = '2c6b1f0a-7d2e-4c3b-9a8f-0e1d2c3b4a59';
    app.server.editFeed = (feed) {
      final marks = [
        for (final item in items) app.server.paymentMarks['$item $due'],
      ];

      return withPayments(
        withForecast(feed),
        [
          for (final (i, item) in items.indexed)
            PaymentView(
              itemId: item,
              occurrence: due,
              amount: euros(24),
              mark: marks[i]?.mark ?? PaymentMark.unpaid,
              transactionId: marks[i]?.transactionId,
            ),
        ],
        suggestions: [
          for (final (i, item) in items.indexed)
            if (marks[i] == null)
              PaymentMatch(
                itemId: item,
                occurrence: due,
                transactionId: [_expense, other][i],
              ),
        ],
      );
    };
    await app.show();
    await app.signIn();
    await app.waitFor(find.text('Is this the Internet payment?'));
    await app.tap(find.text('Yes, paid').first);
    await app.waitFor(find.text(_confirmed));

    expect(
      tester.getTopLeft(find.text(_confirmed)).dy,
      lessThan(tester.getTopLeft(find.text('Is this the Rent payment?')).dy),
    );
    await app.tap(find.text('Yes, paid'));
    await app.waitFor(find.text('The Rent payment is marked as paid'));
    expect(find.text(_confirmed), findsNothing);
  });

  testApp('a refused and a lost confirmation are seen at the offer', (
    tester,
    app,
  ) async {
    await open(app, isMatched: true);
    await app.waitFor(find.text('Yes, paid'));

    app.server.commandRefusal = ('alreadyReviewed', const {});
    await app.tap(find.text('Yes, paid'));
    await app.waitFor(find.text('This transaction is already sorted'));
    expect(find.text('Yes, paid'), findsOneWidget);

    app.server
      ..commandRefusal = null
      ..losesAnswerTo = _command;
    await app.tap(find.text('Yes, paid'));
    // The next sync shows that it was applied.
    await app.waitFor(find.text('44.55'));
    expect(find.text('Yes, paid'), findsNothing);
  });

  testApp('the offer opens the payment, which has the other answers', (
    tester,
    app,
  ) async {
    await open(app, isMatched: true);
    await app.waitFor(find.text('Open the payment'));
    await app.tap(find.text('Open the payment'));
    await app.waitFor(find.text('Which transaction paid it?'));

    expect(find.text('Expense on Card'), findsOneWidget);
    expect(find.text('Paid with this transaction'), findsOneWidget);
    expect(find.text('Skip it in this period'), findsOneWidget);
    await app.tap(find.text('Paid, without a transaction'));
    await app.waitFor(find.text('You can spend'));
    expect(payload(app)['mark'], 'paid');
    expect(payload(app).keys, isNot(contains('transactionId')));
  });

  testApp('the payment is linked to the transaction on its page', (
    tester,
    app,
  ) async {
    await open(app, isMatched: true);
    await openPayment(app);
    await app.tap(find.text('Paid with this transaction'));

    await app.waitFor(find.text('Jan 5, 2027 · Paid'));
    expect(payload(app)['mark'], 'paid');
    expect(payload(app)['transactionId'], _expense);
  });

  testApp('a skipped payment is brought back', (tester, app) async {
    await open(app);
    await openPayment(app);
    await app.tap(find.text('Skip it in this period'));
    await app.waitFor(find.text('Jan 5, 2027 · Skipped in this period'));
    expect(payload(app)['mark'], 'skipped');

    await app.tap(find.text('Internet').first);
    await app.waitFor(find.text('Not counted in this period'));
    // The forecast has only another item.
    expect(find.text('The plan does not change.'), findsOneWidget);
    await app.tap(find.text('Bring it back'));
    await app.waitFor(find.text('Jan 5, 2027 · Not paid yet'));
    expect(payload(app)['mark'], 'unpaid');
  });

  testApp('a skipped payment says when the next one is', (tester, app) async {
    await open(app, mark: PaymentMark.skipped);
    final edit = app.server.editFeed!;
    app.server
      ..editFeed = (feed) {
        final edited = edit(feed);

        return FeedView(
          rev: edited.rev,
          computedFor: edited.computedFor,
          current: edited.current,
          canSpend: edited.canSpend,
          payouts: [
            for (final PayoutView(
                  :expectedDate,
                  :income,
                  :freeBalance,
                  :deductions,
                )
                in edited.payouts)
              PayoutView(
                expectedDate: expectedDate,
                income: income,
                freeBalance: freeBalance,
                deductions: [
                  for (final PayoutDeduction(:kind, :amount, :items)
                      in deductions)
                    PayoutDeduction(
                      kind: kind,
                      amount: amount,
                      items: [
                        for (final CanSpendItem(:amount, :occurrence) in items)
                          CanSpendItem(
                            id: internet,
                            amount: amount,
                            occurrence: occurrence,
                          ),
                      ],
                    ),
                ],
              ),
          ],
        );
      }
      ..change();
    await openPayment(app);

    await app.waitFor(
      find.text('The next one is on Jan 20, 2027, the plan does not change.'),
    );
  });

  testApp('while the payout is late a payment is paid in advance', (
    tester,
    app,
  ) async {
    await open(app, isLate: true);
    await app.tap(find.byIcon(Icons.article_outlined));
    await app.waitFor(find.text('Dec 30 · Next period, not paid yet'));
    await app.tap(find.text('Internet').first);
    await app.waitFor(find.text('It belongs to the next period'));
    expect(find.text('Skip it in this period'), findsNothing);

    await app.tap(find.text('Mark as paid in advance'));
    await app.waitFor(find.text('Dec 30 · Paid in advance'));
    expect(payload(app), {
      'itemId': internet,
      'occurrence': '2026-12-30',
      'mark': 'paid',
    });

    await app.tap(find.text('Internet').first);
    await app.waitFor(find.text('Mark as not paid'));
    await app.submit();
    await app.waitFor(find.text('Dec 30 · Next period, not paid yet'));
  });

  testApp('a payment on the day of the late payout is of the next period', (
    tester,
    app,
  ) async {
    await open(app, isLate: true, date: LocalDate(2026, 12, 15));
    await app.tap(find.byIcon(Icons.article_outlined));
    await app.waitFor(find.text('Dec 15 · Next period, not paid yet'));
    await app.tap(find.text('Internet').first);

    await app.waitFor(find.text('Mark as paid in advance'));
    // The server would refuse it.
    expect(find.text('Skip it in this period'), findsNothing);
  });

  testApp('a payment paid with other money can be corrected', (
    tester,
    app,
  ) async {
    await open(app, mark: PaymentMark.outside);
    await openPayment(app);

    expect(find.text('Paid with other money'), findsOneWidget);
    expect(find.text('It is not subtracted from “can spend”'), findsOneWidget);
    expect(find.text('Mark as not paid'), findsOneWidget);
  });

  testApp('the answer is lost: the same press is repeated, or it is done', (
    tester,
    app,
  ) async {
    await open(app);
    await openPayment(app);
    app.server
      ..losesSync = true
      ..losesAnswerTo = _command;
    await app.tap(find.text('Skip it in this period'));
    await app.waitFor(find.text('Server unavailable'));
    expect(find.text('Mark as paid'), findsOneWidget);

    app.server
      ..losesSync = false
      ..wake();
    // It was applied, so there is nothing to repeat.
    await app.waitFor(find.text('Bring it back'));
    expect(find.text('Server unavailable'), findsNothing);
    expect(app.server.applied, hasLength(1));
  });

  testApp('after a lost answer the button still says what it does', (
    tester,
    app,
  ) async {
    await open(app);
    await openPayment(app);
    app.server
      ..losesSync = true
      ..losesAnswerTo = _command;
    await app.tap(find.text('Mark as paid'));
    await app.waitFor(find.text('Server unavailable'));

    expect(find.text('Mark as paid'), findsOneWidget);
    expect(find.text('Try again'), findsNothing);
  });

  testApp('without a connection nothing is marked, and it says so', (
    tester,
    app,
  ) async {
    await open(app);
    await openPayment(app);
    await app.goOffline();
    await tester.pump();
    await app.tap(find.text('Mark as paid'));

    await app.waitFor(find.text('Server connection needed'));
    expect(app.server.applied, isEmpty);
    expect(find.text('Not paid yet'), findsOneWidget);
  });

  testApp('another device marks it first', (tester, app) async {
    await open(app);
    await openPayment(app);
    app.server
      ..paymentMarks['$internet $due'] = (
        mark: PaymentMark.paid,
        transactionId: _expense,
      )
      ..change();

    await app.waitFor(find.text('Mark as not paid'));
    expect(find.text('Paid'), findsOneWidget);
    expect(find.text('A transaction is linked to it.'), findsOneWidget);
    expect(find.text('Mark as paid'), findsNothing);
  });

  testApp('the day of the payment is moved while it is open', (
    tester,
    app,
  ) async {
    await open(app);
    await openPayment(app);
    app.server
      ..editFeed = editOf(app, date: LocalDate(2027, 1, 10))
      ..change();

    await app.waitFor(
      find.text('This payment is not in the current period any more'),
    );
    expect(find.text('Mark as paid'), findsNothing);
  });

  testApp('a refusal because the payment has changed', (tester, app) async {
    await open(app);
    await openPayment(app);

    for (final code in [
      'closedPeriodsNotRewritten',
      'notFound',
      'invalidPayload',
    ]) {
      app.server.commandRefusal = (code, const {});
      await app.tap(find.text('Skip it in this period'));
      await app.waitFor(find.text('This payment has changed'));
      expect(find.text('Go back and open it again.'), findsOneWidget);
    }
  });

  testApp('a payment above the balance', (tester, app) async {
    await open(app, amount: 1000);
    await app.waitFor(find.text('-19.80'));
    await openPayment(app);
    await app.submit();
    await app.waitFor(find.text('Jan 5, 2027 · Paid'));
    await app.tap(find.byIcon(Icons.notes_rounded));
    await app.waitFor(find.text('44.55'));
  });

  testApp('S-5 the payment opens and is marked with the keyboard', (
    tester,
    app,
  ) async {
    await open(app);
    await openPayment(app);

    Future<void> goTo(String label) async {
      for (var i = 0; i < 20; i++) {
        if (Focus.of(tester.element(find.text(label))).hasPrimaryFocus) return;
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
      }
      fail('No focus on $label');
    }

    await goTo('Skip it in this period');
    await app.act(() => tester.sendKeyEvent(LogicalKeyboardKey.enter));
    await app.waitFor(find.text('Jan 5, 2027 · Skipped in this period'));
  });

  testApp('a screen reader gets the payment and its state', (
    tester,
    app,
  ) async {
    final semantics = tester.ensureSemantics();
    await open(app);
    await app.tap(find.byIcon(Icons.article_outlined));
    await app.waitFor(find.text('Payments of this period'));
    expect(
      find.semantics.byLabel('Internet\n24.00\nJan 5, 2027 · Not paid yet'),
      findsOne,
    );

    await app.tap(find.text('Internet').first);
    await app.waitFor(find.text('Mark as paid'));
    expect(find.semantics.byLabel('Not paid yet\n24.00'), findsOne);
    semantics.dispose();
  });

  for (final (language, size, textScale) in [
    ('ru', const Size(320, 568), 2.0),
    ('en', const Size(320, 568), 2.0),
    ('ru', const Size(390, 844), 1.0),
  ]) {
    testApp('no word is broken: $language, ${size.width.round()}, '
        'x$textScale', (tester, app) async {
      await loadNunito(tester);
      final isRussian = language == 'ru';
      final name = isRussian ? 'Электричество' : 'Electricity';
      await open(
        app,
        isMatched: true,
        name: name,
        amount: 9999999999.99,
        locale: Locale(language),
        size: size,
        textScale: textScale,
      );
      final openIt = find.text(
        isRussian ? 'Открыть платёж' : 'Open the payment',
      );
      await app.waitFor(openIt);
      expect(brokenWords(tester), isEmpty);

      await app.tap(openIt);
      await tester.pumpAndSettle();
      await app.settle();
      expect(brokenWords(tester), isEmpty);
      expect(tester.takeException(), isNull);

      await app.tap(find.byTooltip(isRussian ? 'Назад' : 'Back'));
      await tester.pumpAndSettle();
      await app.tap(find.text(isRussian ? 'Да, оплачен' : 'Yes, paid'));
      await app.waitFor(find.text(isRussian ? 'Отменить' : 'Undo'));
      expect(brokenWords(tester), isEmpty);
      expect(tester.takeException(), isNull);
    });
  }
}
