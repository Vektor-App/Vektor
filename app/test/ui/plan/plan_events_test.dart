import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vektor_app/l10n/app_localizations.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../support/app_harness.dart';
import '../../support/broken_words.dart';
import '../../support/forecast.dart';
import 'plan_support.dart';

YearlyEvent _event(
  String name,
  num amount, {
  LocalDate? date,
  LocalDate? month,
  bool repeats = true,
}) => YearlyEvent(
  name: name,
  amount: euros(amount),
  date: date,
  month: month,
  repeats: repeats,
);

/// The payouts are on the 15th, this period is from November 15 on.
void main() {
  Future<void> openNew(AppHarness app) async {
    await app.tap(find.text('Add an event'));
    await app.waitFor(find.text('New event'));
  }

  testApp('S-6 an event with a date is added, what is missing is said', (
    tester,
    app,
  ) async {
    await openPlan(app);
    await openNew(app);

    expect(app.canSubmit, isFalse);
    expect(find.text('Enter an amount above zero.'), findsOneWidget);
    await type(app, {'Expected amount': '420'});
    expect(find.text('Enter a name.'), findsOneWidget);
    await type(app, {'Name': ' Car insurance '});
    expect(find.text('Choose the date of the event.'), findsOneWidget);
    await pickDay(app, 'Date', '30');
    await app.submit();

    await app.waitFor(find.text('Car insurance'));
    // Said at the bottom, also to a screen reader.
    expect(find.text('The plan is saved'), findsOneWidget);
    expect(find.text('Dec 30, every year'), findsOneWidget);
    expect(find.text('420.00'), findsOneWidget);
    expect(payloadOf(app), {
      'kind': 'yearlyEvent',
      'data': _event(
        'Car insurance',
        420,
        date: LocalDate(2026, 12, 30),
      ).toJson(),
      'effectiveFrom': '2026-12-24',
    });
  });

  testApp('what is said about the last change does not cover the next form', (
    tester,
    app,
  ) async {
    await openPlan(app);
    await openNew(app);
    await type(app, {'Expected amount': '50', 'Name': 'Gift'});
    await pickDay(app, 'Date', '30');
    await app.submit();
    await app.waitFor(find.text('The plan is saved'));

    await openNew(app);
    await tester.pumpAndSettle(const Duration(milliseconds: 50));
    expect(find.text('The plan is saved'), findsNothing);
  });

  testApp('S-6 the payout that an event with a date is subtracted from', (
    tester,
    app,
  ) async {
    await openPlan(
      app,
      plan: (_) => app.server
        ..addPlanVersion(_event('Tax', 150, date: LocalDate(2027, 3, 9)))
        ..addPlanVersion(_event('Trip', 150, date: LocalDate(2027, 3, 15)))
        ..addPlanVersion(_event('Party', 150, date: LocalDate(2029, 3, 9))),
    );
    Future<void> open(String name) async {
      await app.tap(find.text(name));
      await app.waitFor(find.text('Change of the plan'));
    }

    Future<void> close() async {
      await app.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
    }

    await openNew(app);
    await pickDay(app, 'Date', '30');
    expect(
      find.text('It is subtracted in this period, before the next payout.'),
      findsOneWidget,
    );
    await close();

    await open('Tax');
    expect(
      find.text('It is subtracted from the payout on Feb 15.'),
      findsOneWidget,
    );
    await close();
    await open('Trip');
    expect(
      find.text('It is subtracted from the payout on Mar 15.'),
      findsOneWidget,
    );
    await close();
    // After the forecast.
    await open('Party');
    expect(find.textContaining('It is subtracted'), findsNothing);
  });

  testApp('a Russian date does not end a sentence: it has a dot already', (
    tester,
    app,
  ) async {
    await openPlan(
      app,
      locale: const Locale('ru'),
      plan: (_) {
        final gift = app.server.addPlanVersion(
          _event('Gift', 150, date: LocalDate(2027, 3, 9)),
        );
        app.server
          ..addPlanVersion(null, itemId: gift, from: '2026-12-31')
          ..addPlanVersion(_event('Trip', 150, date: LocalDate(2026, 12, 30)))
          ..addPlanVersion(EverydaySpending(euros(900)));
      },
      edit: (feed) => withForecast(feed, rent: 880, everyday: 1900),
    );
    Future<void> open(String name) async {
      await app.tap(find.text(name));
      await app.waitFor(find.text('Изменение плана'));
    }

    await open('Trip');
    expect(
      find.text('С события 30 дек. действует это изменение.'),
      findsOneWidget,
    );
    await app.tap(find.byTooltip('Назад'));
    await tester.pumpAndSettle();

    await open('Gift');
    await pickDay(app, 'С какого дня', '31', ok: 'ОК');
    expect(
      find.text('Выберите день до 31 дек. в поле «С какого дня».'),
      findsOneWidget,
    );
    await app.tap(find.byTooltip('Назад'));
    await tester.pumpAndSettle();

    await open('Повседневные траты');
    await type(app, {'На каждый период': '760'});
    expect(
      find.text(
        'Первая нехватка будет 15 мар., а не 15 февр., если доход осторожный.',
      ),
      findsOneWidget,
    );
  });

  testApp('S-6a an event of a month, only once', (tester, app) async {
    await openPlan(app);
    await openNew(app);
    await type(app, {'Expected amount': '300', 'Name': 'Holiday'});
    await app.tap(find.text('A month'));
    await tester.pump();
    expect(find.text('Choose the month of the event.'), findsOneWidget);
    expect(
      find.text('It is counted in the period that has the 1st of that month.'),
      findsOneWidget,
    );
    await choose(app, 'Month', 'July 2027');
    await app.tap(find.text('Only once'));
    await tester.pump();
    await app.submit();

    await app.waitFor(find.text('Holiday'));
    expect(find.text('July 2027'), findsOneWidget);
    expect(
      payloadOf(app)['data'],
      _event(
        'Holiday',
        300,
        month: LocalDate(2027, 7, 1),
        repeats: false,
      ).toJson(),
    );
  });

  testApp('an event of this period that has passed counts too', (
    tester,
    app,
  ) async {
    await openPlan(app);
    await openNew(app);
    await type(app, {'Expected amount': '50', 'Name': 'Gift'});
    await pickDay(app, 'Date', '10');
    await app.submit();

    await app.waitFor(find.text('Gift'));
    // Else it would begin after its own date.
    expect(payloadOf(app)['effectiveFrom'], '2026-12-10');
  });

  testApp('the month of this period can still be chosen', (tester, app) async {
    await openPlan(app);
    await openNew(app);
    await type(app, {'Expected amount': '50', 'Name': 'Gift'});
    await app.tap(find.text('A month'));
    await tester.pump();
    await choose(app, 'Month', 'December 2026');
    await app.submit();

    await app.waitFor(find.text('Gift'));
    expect(payloadOf(app)['effectiveFrom'], '2026-12-01');
  });

  testApp('the events are in the order of their next dates', (
    tester,
    app,
  ) async {
    await openPlan(
      app,
      plan: (_) => app.server
        ..addPlanVersion(_event('Summer', 1, date: LocalDate(2027, 7, 1)))
        ..addPlanVersion(_event('January', 1, date: LocalDate(2027, 1, 9)))
        ..addPlanVersion(_event('Last week', 1, date: LocalDate(2026, 12, 20))),
    );
    final tops = [
      for (final name in ['January', 'Summer', 'Last week'])
        tester.getTopLeft(find.text(name)).dy,
    ];

    // That of this year is over, the next one is in a year.
    expect(tops, [...tops]..sort());
  });

  testApp('the events of one day are in the order of the alphabet', (
    tester,
    app,
  ) async {
    const names = ['Весілля', 'Іменини', 'Ялинка'];
    await openPlan(
      app,
      plan: (_) {
        for (final name in names.reversed) {
          app.server.addPlanVersion(
            _event(name, 1, date: LocalDate(2027, 1, 9)),
          );
        }
      },
    );
    final tops = [
      for (final name in names) tester.getTopLeft(find.text(name)).dy,
    ];

    expect(tops, [...tops]..sort());
  });

  testApp('a change of an event needs a reason and says when it counts', (
    tester,
    app,
  ) async {
    late String gift;
    await openPlan(
      app,
      plan: (_) => gift = app.server.addPlanVersion(
        _event('Gift', 150, date: LocalDate(2027, 3, 9)),
      ),
    );
    await app.tap(find.text('Gift'));
    await app.waitFor(find.text('Change of the plan'));
    expect(find.text('was 150.00'), findsOneWidget);
    expect(find.text('Nothing has changed yet.'), findsOneWidget);
    expect(
      find.text('It counts from the event on Mar 9, 2027.'),
      findsOneWidget,
    );

    await type(app, {'Expected amount': '200'});
    expect(find.text('Write the reason.'), findsOneWidget);
    await type(app, {'Reason': 'A big birthday'});
    await app.submit();

    await app.waitFor(find.text('200.00'));
    expect(payloadOf(app), {
      'itemId': gift,
      'data': _event('Gift', 200, date: LocalDate(2027, 3, 9)).toJson(),
      'effectiveFrom': '2026-12-24',
      'reason': 'A big birthday',
    });
  });

  testApp('the event of this period that is over changes from its day', (
    tester,
    app,
  ) async {
    await openPlan(
      app,
      plan: (_) => app.server.addPlanVersion(
        _event('Gift', 150, date: LocalDate(2026, 12, 20)),
      ),
    );
    await app.tap(find.text('Gift'));
    await app.waitFor(find.text('Change of the plan'));

    expect(find.text('It counts from the event on Dec 20.'), findsOneWidget);
  });

  testApp('a change after an event that happens once is not lost', (
    tester,
    app,
  ) async {
    await openPlan(
      app,
      plan: (_) => app.server.addPlanVersion(
        _event('Trip', 800, date: LocalDate(2026, 12, 28), repeats: false),
      ),
    );
    await app.tap(find.text('Trip'));
    await app.waitFor(find.text('Change of the plan'));
    await type(app, {'Expected amount': '900', 'Reason': 'Dearer'});
    expect(app.canSubmit, isTrue);
    await pickDay(app, 'From', '30');

    expect(app.canSubmit, isFalse);
    expect(
      find.text(
        'Dec 28 is before the change. Choose an earlier day in “From”.',
      ),
      findsAtLeastNWidgets(1),
    );
  });

  testApp('S-11 a payment is deleted with a reason', (tester, app) async {
    late String gym;
    await openPlan(
      app,
      plan: (card) => gym = app.server.addPlanVersion(
        MandatoryPayment(
          name: 'Gym',
          amount: euros(40),
          frequency: const EveryPeriod(10),
          accountId: card,
        ),
      ),
    );
    await app.tap(find.text('Gym'));
    await app.waitFor(find.text('Delete from the plan'));
    await app.tap(find.text('Delete from the plan'));
    await app.waitFor(find.text('Delete from the plan?'));
    expect(find.text('Gym, 40.00, every period, on the 10th'), findsOneWidget);
    expect(find.text('Closed periods keep it.'), findsOneWidget);
    expect(find.text('Jan 15, 2027'), findsOneWidget);
    // AC-23: not without a reason.
    expect(app.canSubmit, isFalse);
    expect(find.text('Write the reason.'), findsOneWidget);
    await type(app, {'Reason': 'I run outside now'});
    await app.submit();

    await app.waitFor(
      find.text(
        'every period, on the 10th\n'
        'from Jan 15, 2027: deleted from the plan',
      ),
    );
    expect(payloadOf(app), {
      'itemId': gym,
      'effectiveFrom': '2027-01-15',
      'reason': 'I run outside now',
    });

    // Nothing after its last day can be changed or deleted again.
    await app.tap(find.text('Gym'));
    await app.waitFor(find.text('Deleted from Jan 15, 2027'));
    expect(find.text('Delete from the plan'), findsNothing);
    await type(app, {'Amount': '50', 'Reason': 'x'});
    expect(app.canSubmit, isFalse);
  });

  testApp('"Keep" and "back" delete nothing', (tester, app) async {
    await openPlan(
      app,
      plan: (_) => app.server.addPlanVersion(
        _event('Gift', 150, date: LocalDate(2027, 3, 9)),
      ),
    );
    await app.tap(find.text('Gift'));
    await app.waitFor(find.text('Delete from the plan'));
    await app.tap(find.text('Delete from the plan'));
    await app.waitFor(find.text('Delete from the plan?'));
    await app.tap(find.text('Keep'));
    await tester.pumpAndSettle();

    expect(find.text('Change of the plan'), findsOneWidget);
    expect(app.server.applied, isEmpty);
  });

  testApp('a deletion whose answer is lost is not said to have failed', (
    tester,
    app,
  ) async {
    await openPlan(
      app,
      plan: (_) => app.server.addPlanVersion(
        _event('Gift', 150, date: LocalDate(2027, 3, 9)),
      ),
    );
    await app.tap(find.text('Gift'));
    await app.waitFor(find.text('Delete from the plan'));
    await app.tap(find.text('Delete from the plan'));
    await app.waitFor(find.text('Delete from the plan?'));
    await type(app, {'Reason': 'x'});
    loseAnswer(app);
    await app.submit();
    await app.waitFor(find.text('Server unavailable'));
    // It may be deleted already.
    expect(
      tester
          .widget<TextButton>(find.widgetWithText(TextButton, 'Keep'))
          .enabled,
      isFalse,
    );

    app.server.losesSync = false;
    await app.goOnline();
    await app.waitFor(find.text('It is deleted from the plan'));
    expect(find.text('Server unavailable'), findsNothing);
    await app.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();

    // The form of the event is closed too.
    expect(find.text('Yearly events'), findsOneWidget);
    expect(find.text('Gift'), findsNothing);
    expect(app.server.applied, hasLength(1));
  });

  testApp('what another device has deleted already is deleted', (
    tester,
    app,
  ) async {
    await openPlan(
      app,
      plan: (_) => app.server.addPlanVersion(
        _event('Gift', 150, date: LocalDate(2027, 3, 9)),
      ),
    );
    await app.tap(find.text('Gift'));
    await app.waitFor(find.text('Delete from the plan'));
    await app.tap(find.text('Delete from the plan'));
    await app.waitFor(find.text('Delete from the plan?'));
    await type(app, {'Reason': 'x'});
    app.server.commandRefusal = ('notFound', const {});
    await app.submit();

    await app.waitFor(find.text('Yearly events'));
    expect(find.text('It is deleted from the plan'), findsOneWidget);
  });

  testApp('an item that another device has deleted', (tester, app) async {
    await openPlan(
      app,
      plan: (_) => app.server.addPlanVersion(
        _event('Gift', 150, date: LocalDate(2027, 3, 9)),
      ),
    );
    await app.tap(find.text('Gift'));
    await app.waitFor(find.text('Change of the plan'));
    await type(app, {'Expected amount': '200', 'Reason': 'x'});
    app.server.commandRefusal = ('notFound', const {});
    await app.submit();

    await app.waitFor(find.text('It is not in the plan any more'));
  });

  testApp('without a connection the change is not sent, and says so', (
    tester,
    app,
  ) async {
    await openPlan(app);
    await app.goOffline();
    await openNew(app);
    await type(app, {'Expected amount': '50', 'Name': 'Gift'});
    await pickDay(app, 'Date', '30');
    await app.submit();

    await app.waitFor(find.text('Server connection needed'));
    expect(app.server.applied, isEmpty);
  });

  testApp('after a lost answer the event is not added twice', (
    tester,
    app,
  ) async {
    await openPlan(app);
    await openNew(app);
    await type(app, {'Expected amount': '50', 'Name': 'Gift'});
    await pickDay(app, 'Date', '30');
    loseAnswer(app);
    await app.submit();
    await app.waitFor(find.text('Server unavailable'));
    expect(find.textContaining('it will not be added twice'), findsOneWidget);
    // Another amount would be another event.
    expect(
      tester.widget<TextField>(app.field('Expected amount')).enabled,
      isFalse,
    );

    app.server.losesSync = false;
    await app.goOnline();
    await app.tap(find.text('Try again'));
    await app.waitFor(find.text('Dec 30, every year'));
    expect(app.server.applied, hasLength(1));
  });

  group('the “people and the unexpected” line', () {
    FeedView notSet(FeedView feed) =>
        withPlan(withForecast(feed), warnings: const [LineNotSet()]);

    testApp('S-6c, S-6 the line is set together with the account', (
      tester,
      app,
    ) async {
      final semantics = tester.ensureSemantics();
      late String cash;
      final card = await openPlan(
        app,
        plan: (_) {
          cash = app.server.addAccount('Cash');
          app.server.addAccount('Bank', type: 'savings');
        },
        edit: notSet,
      );
      expect(
        find.text(
          'Forecast without a contingency reserve, most likely overstated',
        ),
        findsOneWidget,
      );
      await app.tap(find.text('Set the amount'));
      await app.waitFor(find.text('Keep the reserve on'));
      expect(find.text('Enter an amount, 0 is fine.'), findsOneWidget);

      // AC-90: the account of the payouts, only everyday ones.
      expect(
        find.descendant(
          of: choiceOf('Keep the reserve on'),
          matching: find.text('Card'),
        ),
        findsOneWidget,
      );
      await app.tap(choiceOf('Keep the reserve on'));
      await tester.pumpAndSettle();
      expect(find.text('Bank'), findsNothing);
      await app.tap(find.text('Cash'));
      await tester.pumpAndSettle();
      await type(app, {'For each period': '300'});
      app.server.editFeed = withForecast;
      await app.submit();

      await app.waitFor(
        find.textContaining('for each period, the rest goes to the reserve'),
      );
      expect(find.text('300.00'), findsOneWidget);
      expect(find.textContaining('most likely overstated'), findsNothing);
      expect(payloadOf(app, last: 1), {
        'kind': 'reserveAccount',
        'data': ReserveAccount(cash).toJson(),
        'effectiveFrom': '2026-12-24',
      });
      expect(payloadOf(app), {
        'kind': 'peopleLine',
        'data': PeopleLine(euros(300)).toJson(),
        'effectiveFrom': '2026-12-24',
      });
      expect(card, isNot(cash));
      semantics.dispose();
    });

    testApp('S-6 after a lost answer nothing is saved twice', (
      tester,
      app,
    ) async {
      await openPlan(app, edit: notSet);
      await app.tap(find.text('Set the amount'));
      await app.waitFor(find.text('Keep the reserve on'));
      await type(app, {'For each period': '300'});
      loseAnswer(app);
      await app.submit();
      await app.waitFor(find.text('Server unavailable'));
      expect(app.server.applied, hasLength(1));
      // Another account would be another reserve.
      expect(
        tester.widget<TextField>(app.field('For each period')).enabled,
        isFalse,
      );

      app.server.losesSync = false;
      await app.goOnline();
      await app.tap(find.text('Try again'));
      await app.waitFor(find.textContaining('the rest goes to the reserve'));
      expect(
        [for (final command in app.server.applied) command['type']],
        ['addPlanItem', 'addPlanItem'],
      );
      expect(app.server.planVersions, hasLength(4));
    });

    testApp('S-6 the reserve that another device has added is kept', (
      tester,
      app,
    ) async {
      late String cash;
      await openPlan(
        app,
        edit: notSet,
        plan: (_) => cash = app.server.addAccount('Cash'),
      );
      await app.tap(find.text('Set the amount'));
      await app.waitFor(find.text('Keep the reserve on'));
      await type(app, {'For each period': '300'});
      app.server
        ..addPlanVersion(ReserveAccount(cash))
        ..change();
      // It cannot be chosen any more.
      await app.waitUntil(
        () => find
            .descendant(
              of: choiceOf('Keep the reserve on'),
              matching: find.text('Card'),
            )
            .evaluate()
            .isEmpty,
      );
      expect(find.text('Cash'), findsOneWidget);
      await app.submit();

      await app.waitFor(find.textContaining('the rest goes to the reserve'));
      expect(app.server.applied, hasLength(1));
      expect(payloadOf(app)['kind'], 'peopleLine');
    });

    testApp('S-6b the hint is taken as a new version', (tester, app) async {
      late String line;
      await openPlan(
        app,
        plan: (_) => line = app.server.addPlanVersion(PeopleLine(euros(300))),
        edit: (feed) => withPlan(
          withForecast(feed),
          line: Hint(amount: euros(264), periods: 6),
        ),
      );
      expect(find.text('300.00'), findsOneWidget);
      expect(find.text('Usually you spend 264.00'), findsOneWidget);
      expect(app.server.applied, isEmpty);

      await app.tap(find.text('Use it as the new amount'));
      await app.waitFor(find.text('Change of the plan'));
      expect(find.text('264.00'), findsOneWidget);
      expect(find.text('was 300.00'), findsOneWidget);
      expect(find.text('Keep the reserve on'), findsNothing);
      await type(app, {'Reason': 'As it is'});
      await app.submit();

      await app.waitFor(find.textContaining('from Jan 15, 2027: 264.00'));
      expect(payloadOf(app), {
        'itemId': line,
        'data': PeopleLine(euros(264)).toJson(),
        'effectiveFrom': '2027-01-15',
        'reason': 'As it is',
      });
    });

    testApp('S-6b without labelled expenses there is no hint', (
      tester,
      app,
    ) async {
      await openPlan(
        app,
        plan: (_) => app.server.addPlanVersion(PeopleLine(euros(300))),
      );

      expect(
        find.text('At least 1 closed period with labelled expenses needed.'),
        findsOneWidget,
      );
    });
  });

  testApp('each payout has to cover the regular part of the plan', (
    tester,
    app,
  ) async {
    MandatoryPayment payment(
      String card,
      String name,
      num amount,
      PaymentFrequency frequency,
    ) => MandatoryPayment(
      name: name,
      amount: euros(amount),
      frequency: frequency,
      accountId: card,
    );
    await openPlan(
      app,
      plan: (card) => app.server
        ..addPlanVersion(payment(card, 'Rent', 780, const EveryPeriod(15)))
        ..addPlanVersion(EverydaySpending(euros(900)))
        ..addPlanVersion(PeopleLine(euros(300)))
        ..addPlanVersion(_event('Gift', 150, date: LocalDate(2027, 3, 9))),
    );

    expect(find.text('1,980.00'), findsOneWidget);
    expect(
      find.text('Without yearly events. Expected 2,400.00 to 2,800.00.'),
      findsOneWidget,
    );

    app.server.addPlanVersion(
      payment(
        app.server.accounts.keys.first,
        'Tax',
        600,
        const OnceAYear(month: 5, day: 2),
      ),
    );
    app.server.change();
    await app.waitFor(find.text('Tax'));
    expect(find.text('1,980.00'), findsOneWidget);
    expect(
      find.textContaining('payments that do not come every period'),
      findsOneWidget,
    );
  });

  testApp('a change of the everyday spending shows what it does', (
    tester,
    app,
  ) async {
    await openPlan(
      app,
      plan: (_) => app.server.addPlanVersion(EverydaySpending(euros(900))),
      // 490.2 + 20 a month in the usual, -380 in the cautious variant.
      edit: (feed) => withForecast(feed, rent: 880, everyday: 1900),
    );
    // After January 110.2, after February -269.8.
    await app.tap(find.text('Everyday spending'));
    await app.waitFor(find.text('Change of the plan'));
    await type(app, {'For each period': '870'});
    expect(find.text('30.00 more with each payout'), findsOneWidget);
    expect(
      find.text(
        'If income is cautious, on Feb 15 you are short by 209.80 '
        'instead of 269.80.',
      ),
      findsOneWidget,
    );

    await type(app, {'For each period': '760'});
    expect(
      find.text(
        'If income is cautious, the first shortfall moves from Feb 15 '
        'to Mar 15.',
      ),
      findsOneWidget,
    );
    await type(app, {'For each period': '100'});
    expect(
      find.text('There is no shortfall any more, even if income is cautious.'),
      findsOneWidget,
    );
    await type(app, {'For each period': '1100'});
    expect(find.text('200.00 less with each payout'), findsOneWidget);
    expect(
      find.text(
        'If income is cautious, the first shortfall moves from Feb 15 '
        'to Jan 15.',
      ),
      findsOneWidget,
    );
  });

  testApp('a change planned for later goes on as it is planned', (
    tester,
    app,
  ) async {
    await openPlan(
      app,
      plan: (_) {
        final item = app.server.addPlanVersion(EverydaySpending(euros(900)));
        app.server.addPlanVersion(
          EverydaySpending(euros(1000)),
          itemId: item,
          from: '2027-02-15',
        );
      },
      edit: (feed) => withForecast(feed, rent: 880, everyday: 1900),
    );
    await app.tap(find.text('Everyday spending'));
    await app.waitFor(find.text('Change of the plan'));
    await type(app, {'For each period': '870'});

    // Only of January.
    expect(
      find.text(
        'If income is cautious, on Feb 15 you are short by 239.80 '
        'instead of 269.80.',
      ),
      findsOneWidget,
    );
  });

  testApp('a payment of the next period is not said to have been missed', (
    tester,
    app,
  ) async {
    await openPlan(app, edit: (feed) => withForecast(feed, delayed: true));
    await app.tap(find.text('Add a payment'));
    await app.waitFor(find.text('New payment'));
    // The payout was expected on December 15.
    await choose(app, 'Day', 'the 20th');
    expect(find.textContaining('has already passed'), findsNothing);
    await choose(app, 'Day', 'the 10th');
    expect(find.text('Dec 10 has already passed'), findsOneWidget);
  });

  testApp('every field of a new event is reached with Tab', (
    tester,
    app,
  ) async {
    await openPlan(app);
    await openNew(app);
    final labels = [
      'Expected amount',
      'Name',
      'A date',
      'A month',
      'Date',
      'Every year',
      'Only once',
    ];
    final reached = <String>{};

    for (var i = 0; i < 16; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      final focused = tester.getRect(
        find.byElementPredicate(
          (element) => element == FocusManager.instance.primaryFocus!.context,
        ),
      );
      for (final label in labels) {
        final field = find.ancestor(
          of: find.text(label),
          matching: find.byType(MergeSemantics),
        );
        final area = field.evaluate().isEmpty ? find.text(label) : field.first;
        if (tester.getRect(area).inflate(20).contains(focused.center)) {
          reached.add(label);
        }
      }
    }

    expect(reached, labels.toSet());
  });

  testApp('a screen reader gets an event with its amount', (tester, app) async {
    final semantics = tester.ensureSemantics();
    await openPlan(
      app,
      plan: (_) => app.server.addPlanVersion(
        _event('Gift', 150, date: LocalDate(2027, 3, 9)),
      ),
    );

    expect(
      find.semantics.byLabel('Gift\n150.00\nMar 9, 2027, every year'),
      findsOne,
    );
    semantics.dispose();
  });

  testApp('a wide window has two columns', (tester, app) async {
    await openPlan(app, size: const Size(1280, 720));

    expect(
      tester.getTopLeft(find.text('Yearly events')).dx,
      greaterThan(tester.getTopRight(find.text('Everyday spending')).dx),
    );
  });

  for (final (language, size, textScale) in [
    ('ru', const Size(320, 568), 2.0),
    ('uk', const Size(320, 568), 2.0),
    ('en', const Size(320, 568), 2.0),
    ('ru', const Size(390, 844), 1.0),
    ('ru', const Size(1280, 720), 1.0),
  ]) {
    testApp('no word is broken in the plan, an event and the line: $language, '
        '${size.width.round()}, x$textScale', (tester, app) async {
      await loadNunito(tester);
      final isRussian = language == 'ru';
      final texts = lookupAppLocalizations(Locale(language));
      await openPlan(
        app,
        locale: Locale(language),
        size: size,
        textScale: textScale,
        plan: (_) => app.server
          ..addPlanVersion(
            _event(
              isRussian ? 'Автострахование' : 'Car insurance',
              9999999999.99,
              date: LocalDate(2027, 5, 20),
            ),
          )
          ..addPlanVersion(EverydaySpending(euros(9999999999.99))),
        edit: (feed) =>
            withPlan(withForecast(feed), warnings: const [LineNotSet()]),
      );
      void check() {
        expect(brokenWords(tester), isEmpty);
        expect(tester.takeException(), isNull);
      }

      check();
      Future<void> back() async {
        await app.tap(find.byIcon(Icons.chevron_left_rounded));
        await tester.pumpAndSettle();
      }

      await app.tap(find.text(texts.lineSetAmount));
      await tester.pumpAndSettle();
      check();
      await back();
      await app.tap(find.text(texts.eventAdd));
      await tester.pumpAndSettle();
      await app.tap(find.text(texts.eventInMonth));
      await tester.pump();
      check();
      await back();
      await app.tap(find.text(isRussian ? 'Автострахование' : 'Car insurance'));
      await tester.pumpAndSettle();
      check();
      await app.tap(find.text(texts.planDelete));
      await tester.pumpAndSettle();
      check();
    });
  }
}
