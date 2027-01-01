import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vektor_app/l10n/app_localizations.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../support/app_harness.dart';
import '../../support/broken_words.dart';
import '../../support/field_gaps.dart';
import '../../support/forecast.dart';
import 'plan_support.dart' show chooseDay;

const _each = 'for each period: food, transport and other small things';

/// The payouts are on the 15th, the next one is on January 15.
void main() {
  late String card;

  MandatoryPayment payment(
    String name,
    num amount, {
    PaymentFrequency frequency = const EveryPeriod(5),
    LocalDate? from,
    LocalDate? to,
  }) => MandatoryPayment(
    name: name,
    amount: euros(amount),
    frequency: frequency,
    accountId: card,
    from: from,
    to: to,
  );

  Future<void> openPlan(
    AppHarness app, {
    void Function()? plan,
    FeedView Function(FeedView feed) edit = withForecast,
    Locale locale = const Locale('en'),
    Size size = const Size(390, 844),
    double textScale = 1,
    Brightness brightness = Brightness.light,
  }) async {
    card = app.server.addAccount('Card');
    app.server
      ..editFeed = edit
      ..addPlanVersion(IncomeSchedule(day: 15, accountId: card))
      ..addPlanVersion(
        ExpectedIncome(
          usual: IncomeAmount(euros(2800)),
          cautious: IncomeAmount(euros(2400)),
        ),
      );
    plan?.call();

    await app.show(
      locale: locale,
      size: size,
      textScale: textScale,
      brightness: brightness,
    );
    await app.signIn();
    await app.tap(find.byIcon(Icons.article_outlined));
    await app.waitFor(find.byIcon(Icons.chevron_right_rounded));
  }

  Map<String, Object?> payload(AppHarness app) =>
      app.server.applied.last['payload']! as Map<String, Object?>;

  Finder choiceOf(String label) => find.descendant(
    of: find.ancestor(
      of: find.text(label),
      matching: find.byType(MergeSemantics),
    ),
    matching: find.byType(InkWell),
  );

  Future<void> choose(
    WidgetTester tester,
    AppHarness app,
    String label,
    String value,
  ) async {
    await app.tap(choiceOf(label));
    await tester.pumpAndSettle();
    await tester.enterText(app.field('Search'), value);
    await tester.pump();
    await app.tap(find.text(value).last);
    await tester.pumpAndSettle();
  }

  Future<void> pickDay(
    WidgetTester tester,
    AppHarness app,
    Finder opener,
    String day,
  ) async {
    await app.tap(opener);
    await tester.pumpAndSettle();
    await tester.tap(find.text(day).last);
    await tester.pump();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    await app.settle();
  }

  Future<void> openNew(AppHarness app) async {
    await app.tap(find.text('Add a payment'));
    await app.waitFor(find.text('New payment'));
  }

  Future<void> fill(WidgetTester tester, AppHarness app) async {
    await tester.enterText(app.field('Amount'), '24');
    await tester.enterText(app.field('Name'), ' Internet ');
    await tester.pump();
  }

  testApp('S-5 a payment is added, and what is missing is said', (
    tester,
    app,
  ) async {
    await openPlan(app);
    expect(find.textContaining('will be here soon'), findsNothing);
    await openNew(app);

    expect(app.canSubmit, isFalse);
    expect(find.text('Enter an amount above zero.'), findsOneWidget);
    await tester.enterText(app.field('Amount'), '24');
    await tester.pump();
    expect(find.text('Enter a name.'), findsOneWidget);
    await tester.enterText(app.field('Name'), 'x' * 201);
    await tester.pump();
    expect(
      find.text('A name has at most 200 characters.'),
      findsAtLeastNWidgets(1),
    );
    expect(app.canSubmit, isFalse);
    await fill(tester, app);
    expect(find.text('Choose the day of the payment.'), findsOneWidget);
    await chooseDay(app, 'Day', 5);
    await app.submit();

    await app.waitFor(find.text('Internet'));
    expect(find.text('every period, on the 5th'), findsOneWidget);
    expect(find.text('24.00'), findsOneWidget);
    expect(payload(app), {
      'kind': 'mandatoryPayment',
      'data': payment('Internet', 24).toJson(),
      'effectiveFrom': '2026-12-24',
    });
  });

  testApp('a label is nearer to its field than to the one above', (
    tester,
    app,
  ) async {
    await openPlan(app);
    await openNew(app);
    await app.tap(find.text('Once a year'));
    await tester.pumpAndSettle();

    final gaps = fieldGaps(tester);
    expect(gaps.map((field) => field.label), [
      'How often',
      'Month',
      'Day',
      'Account',
      'From',
      'Until',
    ]);
    expect(gaps.map((field) => field.gap), everyElement(moreOrLessEquals(12)));
  });

  testApp('a payment whose day has passed is said, and can be counted', (
    tester,
    app,
  ) async {
    await openPlan(app);
    await openNew(app);
    await fill(tester, app);
    await chooseDay(app, 'Day', 28);
    expect(find.text('The first payment is on Dec 28.'), findsOneWidget);
    // That of November is before today too, but it is in this period.
    expect(find.text('Nov 28 has already passed'), findsOneWidget);
    await chooseDay(app, 'Day', 24);
    expect(find.text('The first payment is on Dec 24.'), findsOneWidget);

    await chooseDay(app, 'Day', 5);
    expect(find.text('The first payment is on Jan 5, 2027.'), findsOneWidget);
    expect(find.text('Dec 5 has already passed'), findsOneWidget);
    expect(
      find.text('That payment is not subtracted from “can spend”.'),
      findsOneWidget,
    );
    await app.tap(find.text('Count it too'));
    await tester.pump();
    expect(find.textContaining('has already passed'), findsNothing);
    expect(find.text('The first payment is on Dec 5.'), findsOneWidget);
    expect(find.text('Dec 5'), findsOneWidget);
    await app.submit();

    await app.waitFor(find.text('every period, on the 5th'));
    expect(payload(app)['effectiveFrom'], '2026-12-05');
  });

  testApp('a day before the current period has nothing to count', (
    tester,
    app,
  ) async {
    await openPlan(
      app,
      edit: (feed) {
        final FeedView(:current, :canSpend, :payouts, :rev, :computedFor) =
            withForecast(feed);

        return FeedView(
          rev: rev,
          computedFor: computedFor,
          current: CurrentPeriodView(
            kind: current.kind,
            start: LocalDate(2026, 12, 15),
            balances: current.balances,
          ),
          canSpend: canSpend,
          payouts: payouts,
        );
      },
    );
    await openNew(app);
    await fill(tester, app);
    await chooseDay(app, 'Day', 14);
    expect(find.textContaining('has already passed'), findsNothing);
    await chooseDay(app, 'Day', 15);
    expect(find.text('Dec 15 has already passed'), findsOneWidget);
  });

  testApp('the first payment is said for every frequency', (tester, app) async {
    await openPlan(app);
    await openNew(app);
    await fill(tester, app);
    expect(find.text('A period goes from payout to payout.'), findsOneWidget);

    await app.tap(find.text('Once a year'));
    await choose(tester, app, 'Month', 'December');
    await chooseDay(app, 'Day', 5);
    expect(find.text('The first payment is on Dec 5, 2027.'), findsOneWidget);
    expect(find.text('Dec 5 has already passed'), findsOneWidget);
    await choose(tester, app, 'Month', 'October');
    // Not in this period.
    expect(find.text('The first payment is on Oct 5, 2027.'), findsOneWidget);
    expect(find.textContaining('has already passed'), findsNothing);

    await app.tap(find.text('Once every few periods'));
    await tester.pump();
    expect(find.text('Dec 5 has already passed'), findsOneWidget);

    await app.tap(find.text('On certain dates'));
    await tester.pump();
    await pickDay(tester, app, find.text('Add a date'), '10');
    expect(find.text('The first payment is on Dec 10.'), findsOneWidget);
    expect(find.textContaining('has already passed'), findsNothing);
  });

  testApp('no first payment after the end', (tester, app) async {
    await openPlan(app);
    await openNew(app);
    await fill(tester, app);
    await chooseDay(app, 'Day', 5);
    await pickDay(tester, app, choiceOf('Until'), '31');
    expect(find.textContaining('The first payment'), findsNothing);
  });

  testApp('after a lost answer the payment is not added twice', (
    tester,
    app,
  ) async {
    await openPlan(app);
    await openNew(app);
    await fill(tester, app);
    await chooseDay(app, 'Day', 5);
    app.server
      ..losesSync = true
      ..losesAnswerTo = 'POST /v1/commands';
    await app.submit();
    await app.waitFor(find.text('Server unavailable'));
    expect(find.textContaining('it will not be added twice'), findsOneWidget);
    // Another amount would be another payment.
    expect(tester.widget<TextField>(app.field('Amount')).enabled, isFalse);

    app.server.losesSync = false;
    await app.goOnline();
    await app.tap(find.text('Try again'));
    await app.waitFor(find.text('every period, on the 5th'));
    expect(app.server.applied, hasLength(1));
  });

  testApp('once every few periods is counted from the first payment', (
    tester,
    app,
  ) async {
    await openPlan(app);
    await openNew(app);
    await fill(tester, app);
    await app.tap(find.text('Once every few periods'));
    await choose(tester, app, 'Every', '3 periods');
    await chooseDay(app, 'Day', 31);
    expect(
      find.text(
        'The first payment is on Dec 31.\n'
        'In a shorter month, its last day.',
      ),
      findsOneWidget,
    );
    await chooseDay(app, 'Day', 5);
    expect(find.text('The first payment is on Jan 5, 2027.'), findsOneWidget);
    await app.submit();

    await app.waitFor(find.text('once every 3 periods, on the 5th'));
    expect(
      payload(app)['data'],
      payment(
        'Internet',
        24,
        frequency: const EveryNPeriods(periods: 3, day: 5),
        from: LocalDate(2026, 12, 24),
      ).toJson(),
    );
  });

  testApp('once a year, only days that the month has', (tester, app) async {
    await openPlan(app);
    await openNew(app);
    await fill(tester, app);
    await app.tap(find.text('Once a year'));
    await choose(tester, app, 'Month', 'March');
    await chooseDay(app, 'Day', 31);
    await choose(tester, app, 'Month', 'February');
    // It has no 31st.
    expect(find.text('the 29th'), findsOneWidget);
    await app.submit();

    await app.waitFor(find.text('once a year, on Feb 29'));
    expect(
      payload(app)['data'],
      payment(
        'Internet',
        24,
        frequency: const OnceAYear(month: 2, day: 29),
      ).toJson(),
    );
  });

  testApp('certain dates are added, deleted and sorted', (tester, app) async {
    await openPlan(app);
    await openNew(app);
    await fill(tester, app);
    await app.tap(find.text('On certain dates'));
    await tester.pump();
    expect(find.text('Add a date.'), findsOneWidget);
    expect(app.canSubmit, isFalse);

    for (final day in ['31', '10', '28']) {
      await pickDay(tester, app, find.text('Add a date'), day);
    }
    expect(find.text('Dec 31'), findsOneWidget);
    // A date twice would be one press without a result.
    await app.tap(find.text('Add a date'));
    await tester.pumpAndSettle();
    final picker = tester.widget<DatePickerDialog>(
      find.byType(DatePickerDialog),
    );
    expect(picker.selectableDayPredicate!(DateTime(2026, 12, 31)), isFalse);
    expect(picker.selectableDayPredicate!(DateTime(2026, 12, 30)), isTrue);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    await app.tap(find.byTooltip('Delete Dec 31'));
    await app.submit();

    await app.waitFor(find.text('on Dec 10, Dec 28'));
    // The one in the past belongs to the current period.
    expect(payload(app)['effectiveFrom'], '2026-12-10');
    expect(
      payload(app)['data'],
      payment(
        'Internet',
        24,
        frequency: SpecificDates([
          LocalDate(2026, 12, 10),
          LocalDate(2026, 12, 28),
        ]),
      ).toJson(),
    );
  });

  testApp('a payment has an end, not before its start', (tester, app) async {
    await openPlan(app);
    await openNew(app);
    await fill(tester, app);
    await chooseDay(app, 'Day', 5);
    await pickDay(tester, app, choiceOf('Until'), '31');
    expect(find.text('Dec 31'), findsOneWidget);
    await app.tap(find.text('Remove the end date'));
    await tester.pump();
    expect(find.text('No end date'), findsOneWidget);
    await pickDay(tester, app, choiceOf('Until'), '28');
    await pickDay(tester, app, choiceOf('From'), '31');

    expect(app.canSubmit, isFalse);
    expect(find.text('Choose Dec 31 or a later day.'), findsNWidgets(2));
    // The later start was chosen, so nothing is missed.
    expect(find.textContaining('has already passed'), findsNothing);
    await pickDay(tester, app, choiceOf('Until'), '31');
    await app.submit();
    await app.waitFor(
      find.text('from Dec 31: 24.00, every period, on the 5th, until Dec 31'),
    );
    expect(payload(app)['effectiveFrom'], '2026-12-31');
    expect((payload(app)['data']! as Map)['to'], '2026-12-31');
  });

  testApp('a payment changes with a reason from the next payout on', (
    tester,
    app,
  ) async {
    late String internet;
    await openPlan(
      app,
      plan: () => internet = app.server.addPlanVersion(payment('Internet', 24)),
    );
    await app.tap(find.text('Internet'));
    await app.waitFor(find.text('Change of the plan'));
    expect(find.text('24.00'), findsOneWidget);
    expect(find.text('was 24.00'), findsOneWidget);
    expect(find.text('Jan 15, 2027'), findsOneWidget);
    expect(find.text('Nothing has changed yet.'), findsOneWidget);

    await tester.enterText(app.field('Amount'), '30');
    await tester.pump();
    expect(find.text('Write the reason.'), findsOneWidget);
    await tester.enterText(app.field('Reason'), 'Faster');
    await tester.pump();
    await app.submit();

    await app.waitFor(
      find.text(
        'every period, on the 5th\n'
        'from Jan 15, 2027: 30.00, every period, on the 5th',
      ),
    );
    expect(payload(app), {
      'itemId': internet,
      'data': payment('Internet', 30).toJson(),
      'effectiveFrom': '2027-01-15',
      'reason': 'Faster',
    });
  });

  testApp('a change keeps the start of the cycle', (tester, app) async {
    final water = payment(
      'Water',
      60,
      frequency: const EveryNPeriods(periods: 3, day: 5),
      from: LocalDate(2026, 11, 1),
    );
    await openPlan(app, plan: () => app.server.addPlanVersion(water));
    await app.tap(find.text('Water'));
    await app.waitFor(find.text('Change of the plan'));
    expect(find.text('Starting on'), findsOneWidget);
    expect(find.text('Nov 1'), findsOneWidget);

    await tester.enterText(app.field('Amount'), '65');
    await tester.enterText(app.field('Reason'), 'New price');
    await tester.pump();
    await app.submit();
    await app.waitFor(find.text('Water'));

    final data = payload(app)['data']! as Map;
    expect(data['from'], '2026-11-01');
    expect(data['amount'], euros(65).toJson());
  });

  testApp('a new date before the day of the change is not lost', (
    tester,
    app,
  ) async {
    await openPlan(
      app,
      plan: () => app.server.addPlanVersion(
        payment(
          'Tyres',
          60,
          frequency: SpecificDates([LocalDate(2026, 12, 10)]),
        ),
      ),
    );
    await app.tap(find.text('Tyres'));
    await app.waitFor(find.text('Change of the plan'));
    await tester.enterText(app.field('Reason'), 'Once more');
    await pickDay(tester, app, find.text('Add a date'), '30');

    expect(app.canSubmit, isFalse);
    expect(
      find.text(
        'Dec 30 is before the change. Choose an earlier day in “From”.',
      ),
      findsOneWidget,
    );
  });

  testApp('without an account there is no payment', (tester, app) async {
    await app.show();
    await app.signIn();
    await app.tap(find.text('Plan'));
    await app.waitFor(find.text('Mandatory payments'));
    expect(find.text('Add a payment'), findsNothing);
    expect(
      find.text('Add an account first: payments are taken from it.'),
      findsOneWidget,
    );

    await app.tap(find.text('Add an account'));
    await app.waitFor(find.text('New account'));
  });

  testApp('S-5c everyday spending is set without a reason', (
    tester,
    app,
  ) async {
    await openPlan(
      app,
      edit: (feed) => withPayments(withForecast(feed), [], spent: 410),
    );
    expect(find.text('Spent since Nov 15'), findsOneWidget);
    expect(find.text('410.00'), findsOneWidget);
    // Of the line too.
    expect(find.text('Not enough data'), findsNWidgets(2));
    expect(find.text('At least 1 closed period needed.'), findsOneWidget);
    expect(find.text('Use it as the new amount'), findsNothing);

    await app.tap(find.text('not set\nfood, transport and other small things'));
    await app.waitFor(find.text('For each period'));
    expect(find.text('food, transport and other small things'), findsOneWidget);
    expect(find.text('Enter an amount, 0 is fine.'), findsOneWidget);
    expect(find.text('Reason'), findsNothing);
    await tester.enterText(app.field('For each period'), '900');
    await tester.pump();
    await app.submit();

    await app.waitFor(find.text('900.00'));
    expect(find.text(_each), findsOneWidget);
    expect(payload(app), {
      'kind': 'everydaySpending',
      'data': EverydaySpending(euros(900)).toJson(),
      'effectiveFrom': '2026-12-24',
    });
  });

  testApp('after a lost answer the first everyday amount cannot be changed', (
    tester,
    app,
  ) async {
    await openPlan(
      app,
      edit: (feed) => withPayments(withForecast(feed), [], spent: 410),
    );
    await app.tap(find.text('not set\nfood, transport and other small things'));
    await app.waitFor(find.text('For each period'));
    await tester.enterText(app.field('For each period'), '900');
    await tester.pump();
    app.server
      ..losesSync = true
      ..losesAnswerTo = 'POST /v1/commands';
    await app.submit();
    await app.waitFor(find.textContaining('it will not be added twice'));
    final field = tester.widget<TextField>(app.field('For each period'));
    expect(field.enabled, isFalse);

    app.server.losesSync = false;
    await app.goOnline();
    await app.tap(find.text('Try again'));
    await app.waitFor(find.text('900.00'));
    expect(app.server.applied, hasLength(1));
  });

  testApp('S-5c the hint changes nothing until it is taken with a reason', (
    tester,
    app,
  ) async {
    late String everyday;
    await openPlan(
      app,
      plan: () =>
          everyday = app.server.addPlanVersion(EverydaySpending(euros(900))),
      edit: (feed) => withPayments(
        withForecast(feed),
        [],
        everyday: Hint(amount: euros(872.4), periods: 6),
      ),
    );
    expect(find.text('900.00'), findsOneWidget);
    expect(find.text('Usually you spend 872.40'), findsOneWidget);
    expect(find.text('The average of 6 closed periods.'), findsOneWidget);

    await app.tap(find.text('Use it as the new amount'));
    await app.waitFor(find.text('Change of the plan'));
    expect(find.text('872.40'), findsOneWidget);
    expect(find.text('was 900.00'), findsOneWidget);
    expect(find.text('Write the reason.'), findsOneWidget);
    expect(app.server.applied, isEmpty);
    await tester.enterText(app.field('Reason'), 'As it is');
    await tester.pump();
    await app.submit();

    await app.waitFor(find.text('$_each\nfrom Jan 15, 2027: 872.40'));
    expect(payload(app), {
      'itemId': everyday,
      'data': EverydaySpending(euros(872.4)).toJson(),
      'effectiveFrom': '2027-01-15',
      'reason': 'As it is',
    });
  });

  for (final (spent, text) in [
    (420, 'It is 120.00 more than planned.'),
    (300, null),
    (299, null),
  ]) {
    testApp('S-5c $spent spent of 300', (tester, app) async {
      await openPlan(
        app,
        plan: () => app.server.addPlanVersion(EverydaySpending(euros(300))),
        edit: (feed) => withPayments(withForecast(feed), [], spent: spent),
      );

      expect(find.text('Spent since Nov 15'), findsOneWidget);
      expect(
        find.textContaining('more than planned'),
        text == null ? findsNothing : findsOneWidget,
      );
      if (text != null) expect(find.text(text), findsOneWidget);
    });
  }

  testApp('S-5c while the payout is late, the plan before it is meant', (
    tester,
    app,
  ) async {
    late String everyday;
    await openPlan(
      app,
      plan: () {
        everyday = app.server.addPlanVersion(EverydaySpending(euros(300)));
        app.server.addPlanVersion(
          EverydaySpending(euros(900)),
          from: '2026-12-15',
          itemId: everyday,
        );
      },
      edit: (feed) =>
          withPayments(withForecast(feed, delayed: true), [], spent: 420),
    );

    expect(find.text('It is 120.00 more than planned.'), findsOneWidget);
  });

  for (final (amount, title) in [
    (0, 'Usually you spend 0.00'),
    (-12, 'Usually you spend -12.00'),
    (900, 'Usually you spend 900.00'),
  ]) {
    testApp('a hint of $amount is not offered as the new amount', (
      tester,
      app,
    ) async {
      await openPlan(
        app,
        plan: () => app.server.addPlanVersion(EverydaySpending(euros(900))),
        edit: (feed) => withPayments(
          withForecast(feed),
          [],
          spent: amount,
          everyday: Hint(amount: euros(amount), periods: 1),
        ),
      );

      expect(find.text(title), findsOneWidget);
      expect(
        find.textContaining('The average of 1 closed period.'),
        findsOneWidget,
      );
      expect(find.text('Use it as the new amount'), findsNothing);
      expect(
        find.textContaining('More came back than was spent.'),
        amount < 0 ? findsNWidgets(2) : findsNothing,
      );
    });
  }

  testApp('the forms stay above the keyboard, Enter goes on', (
    tester,
    app,
  ) async {
    await openPlan(app);
    await openNew(app);
    await fill(tester, app);
    await chooseDay(app, 'Day', 5);
    tester.view.viewInsets = const FakeViewPadding(bottom: 400);
    await tester.pump();
    await tester.showKeyboard(app.field('Name'));
    await tester.pumpAndSettle();

    expect(
      tester.getRect(find.byType(FilledButton)).bottom,
      lessThanOrEqualTo(444),
    );
  });

  testApp('every field of a new payment is reached with Tab', (
    tester,
    app,
  ) async {
    await openPlan(app);
    await openNew(app);
    final reached = <String>{};

    for (var i = 0; i < 20; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      final focused = FocusManager.instance.primaryFocus!.context!;
      for (final label in ['Amount', 'Name', 'Every period', 'Day', 'Until']) {
        final texts = find.text(label).evaluate();
        final field = find.ancestor(
          of: find.byElementPredicate((element) => element == focused),
          matching: find.byType(MergeSemantics),
        );
        if (texts.isNotEmpty &&
            find
                .descendant(of: field, matching: find.text(label))
                .evaluate()
                .isNotEmpty) {
          reached.add(label);
        }
      }
    }

    expect(reached, {'Amount', 'Name', 'Every period', 'Day', 'Until'});
  });

  testApp('a screen reader gets a payment with its amount', (
    tester,
    app,
  ) async {
    final semantics = tester.ensureSemantics();
    await openPlan(
      app,
      plan: () => app.server.addPlanVersion(payment('Internet', 24)),
      edit: (feed) => withPayments(withForecast(feed), [], spent: 410),
    );

    expect(
      find.semantics.byLabel('Internet\n24.00\nevery period, on the 5th'),
      findsOne,
    );
    expect(find.semantics.byLabel('Spent since Nov 15\n410.00'), findsOne);
    expect(
      find.semantics.byPredicate(
        (node) =>
            node.label == 'Mandatory payments' &&
            node.getSemanticsData().flagsCollection.isHeader,
      ),
      findsOne,
    );
    semantics.dispose();
  });

  for (final (language, size, textScale) in [
    ('ru', const Size(320, 568), 2.0),
    ('uk', const Size(320, 568), 2.0),
    ('en', const Size(320, 568), 2.0),
    ('ru', const Size(390, 844), 1.0),
    ('ru', const Size(1440, 900), 1.0),
  ]) {
    testApp('no word is broken in the plan and its forms: $language, '
        '${size.width.round()}, x$textScale', (tester, app) async {
      await loadNunito(tester);
      final isRussian = language == 'ru';
      final texts = lookupAppLocalizations(Locale(language));
      await openPlan(
        app,
        locale: Locale(language),
        size: size,
        textScale: textScale,
        plan: () => app.server
          ..addPlanVersion(
            payment(isRussian ? 'Электричество' : 'Electricity', 9999999999.99),
          )
          ..addPlanVersion(EverydaySpending(euros(900)))
          ..addPlanVersion(
            payment('Internet', 40, frequency: const EveryPeriod(28)),
          ),
        edit: (feed) => withPayments(
          withForecast(feed),
          [],
          spent: 9999999999.99,
          everyday: Hint(amount: euros(872.4), periods: 6),
        ),
      );
      expect(brokenWords(tester), isEmpty);
      expect(tester.takeException(), isNull);

      await app.tap(find.text(texts.paymentAdd));
      await tester.pumpAndSettle();
      for (final frequency in [
        texts.paymentEveryPeriods,
        texts.paymentOnceAYear,
        texts.paymentOnDates,
      ]) {
        expect(brokenWords(tester), isEmpty);
        await app.tap(find.text(frequency));
        await tester.pump();
      }
      expect(brokenWords(tester), isEmpty);
      expect(tester.takeException(), isNull);
    });
  }
}
