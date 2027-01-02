import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vektor_app/src/ui/plan/income_screen.dart';
import 'package:vektor_app/src/ui/plan/payout_setup_screen.dart';
import 'package:vektor_app/src/ui/plan/schedule_screen.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../support/app_harness.dart';
import '../../support/columns.dart';
import '../../support/broken_words.dart';
import '../../support/forecast.dart';
import 'plan_support.dart' show dayOf;

ExpectedIncome _income(int usual, int cautious) => ExpectedIncome(
  usual: IncomeAmount(euros(usual)),
  cautious: IncomeAmount(euros(cautious)),
);

/// The payouts are on the 15th, the next one is on January 15.
void main() {
  late String card;
  late String schedule;
  late String income;

  Future<void> openPlan(
    AppHarness app, {
    FeedView Function(FeedView feed) edit = withForecast,
    ExpectedIncome? planned,
    Locale locale = const Locale('en'),
    Size size = const Size(390, 844),
    double textScale = 1,
  }) async {
    card = app.server.addAccount('Card');
    app.server.editFeed = edit;
    schedule = app.server.addPlanVersion(
      IncomeSchedule(day: 15, accountId: card),
    );
    income = app.server.addPlanVersion(_income(2800, 2400));
    if (planned != null) {
      app.server.addPlanVersion(planned, from: '2027-03-01', itemId: income);
    }

    await app.show(locale: locale, size: size, textScale: textScale);
    await app.signIn();
    await app.tap(find.byIcon(Icons.article_outlined));
    await app.waitFor(find.byIcon(Icons.chevron_right_rounded));
  }

  Map<String, Object?> payload(AppHarness app) =>
      app.server.applied.last['payload']! as Map<String, Object?>;

  testApp('without payouts the plan starts with them', (tester, app) async {
    app.server.addAccount('Card');
    await app.show();
    await app.signIn();
    await app.tap(find.text('Plan'));
    await app.waitFor(find.text('Start with your income'));

    await app.submit();

    await app.waitFor(find.byType(PayoutSetupScreen));
  });

  testApp('shows what is in force and what is planned', (tester, app) async {
    await openPlan(app, planned: _income(1500, 1000));

    expect(find.text('Start with your income'), findsNothing);
    expect(find.text('the 15th, Card'), findsOneWidget);
    expect(
      find.text(
        'usual 2,800.00, cautious 2,400.00\n'
        'from Mar 1, 2027: usual 1,500.00, cautious 1,000.00',
      ),
      findsOneWidget,
    );
  });

  testApp('another income needs a reason, from the next payout on', (
    tester,
    app,
  ) async {
    await openPlan(app);
    await app.tap(find.text('Expected income'));
    await app.waitFor(find.byType(IncomeScreen));
    expect(find.text('2800.00'), findsOneWidget);
    expect(find.text('Jan 15, 2027'), findsOneWidget);
    expect(find.text('Nothing has changed yet.'), findsOneWidget);

    await tester.enterText(app.field('Usual income'), '2000');
    await tester.pump();
    expect(
      find.text('Cautious income cannot be greater than usual.'),
      findsOneWidget,
    );
    await tester.enterText(app.field('Cautious income'), '1700');
    await tester.pump();
    expect(find.text('Write the reason.'), findsOneWidget);
    expect(app.canSubmit, isFalse);
    await tester.enterText(app.field('Reason'), ' Fewer hours ');
    await tester.pump();
    await app.submit();

    await app.waitFor(
      find.text(
        'usual 2,800.00, cautious 2,400.00\n'
        'from Jan 15, 2027: usual 2,000.00, cautious 1,700.00',
      ),
    );
    expect(payload(app), {
      'itemId': income,
      'data': _income(2000, 1700).toJson(),
      'effectiveFrom': '2027-01-15',
      'reason': 'Fewer hours',
    });
  });

  testApp('income 0 from a chosen day', (tester, app) async {
    await openPlan(app);
    await app.tap(find.text('Expected income'));
    await app.waitFor(find.byType(IncomeScreen));

    await app.tap(find.text('Jan 15, 2027'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('28'));
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    await tester.enterText(app.field('Usual income'), '0');
    await tester.enterText(app.field('Cautious income'), '0');
    await tester.enterText(app.field('Reason'), 'The contract ended');
    await tester.pump();
    await app.submit();

    await app.waitFor(find.text('Payout day'));
    expect(payload(app)['effectiveFrom'], '2027-01-28');
    expect(payload(app)['data'], _income(0, 0).toJson());
  });

  testApp('a planned change can be taken back from its day on', (
    tester,
    app,
  ) async {
    await openPlan(app, planned: _income(1500, 1000));
    await app.tap(find.text('Expected income'));
    await app.waitFor(find.byType(IncomeScreen));
    await tester.enterText(app.field('Reason'), 'The contract goes on');
    await tester.pump();
    expect(find.text('Nothing has changed yet.'), findsOneWidget);

    await app.tap(find.text('Jan 15, 2027'));
    await tester.pumpAndSettle();
    for (var i = 0; i < 2; i++) {
      await tester.tap(find.byTooltip('Next month'));
      await tester.pumpAndSettle();
    }
    await tester.tap(find.text('1'));
    await tester.pump();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    await app.settle();
    expect(find.text('Mar 1, 2027'), findsOneWidget);
    expect(find.text('Nothing has changed yet.'), findsNothing);
    await app.submit();

    await app.waitFor(find.text('Payout day'));
    expect(payload(app)['effectiveFrom'], '2027-03-01');
    expect(payload(app)['data'], _income(2800, 2400).toJson());
  });

  testApp('days before the current period cannot be chosen', (
    tester,
    app,
  ) async {
    await openPlan(app);
    await app.tap(find.text('Expected income'));
    await app.waitFor(find.byType(IncomeScreen));
    await app.tap(find.text('Jan 15, 2027'));
    await tester.pumpAndSettle();

    expect(
      tester.widget<DatePickerDialog>(find.byType(DatePickerDialog)).firstDate,
      DateTime(2026, 11, 15),
    );
  });

  for (final (language, width) in [
    ('ru', 320.0),
    ('uk', 320.0),
    ('en', 320.0),
    ('ru', 390.0),
  ]) {
    testApp('no letter of the calendar is cut: $language, ${width.round()}', (
      tester,
      app,
    ) async {
      await loadNunito(tester);
      await openPlan(
        app,
        locale: Locale(language),
        size: Size(width, 640),
        textScale: 2,
      );
      // The income is under the payout day.
      await app.tap(find.byIcon(Icons.chevron_right_rounded).at(1));
      await tester.pumpAndSettle();
      await app.tap(find.byIcon(Icons.chevron_right_rounded).last);
      await tester.pumpAndSettle();

      final texts = find.descendant(
        of: find.byType(DatePickerDialog),
        matching: find.byType(RichText),
      );
      expect(texts, findsAtLeast(31));
      for (final text in tester.renderObjectList<RenderParagraph>(texts)) {
        expect(
          text.didExceedMaxLines,
          isFalse,
          reason: text.text.toPlainText(),
        );
      }
    });
  }

  testApp('a refusal of the date and of the reason', (tester, app) async {
    await openPlan(app);
    await app.tap(find.text('Expected income'));
    await app.waitFor(find.byType(IncomeScreen));
    await tester.enterText(app.field('Usual income'), '3000');
    await tester.enterText(app.field('Reason'), 'New rate');
    await tester.pump();

    app.server.commandRefusal = ('closedPeriodsNotRewritten', const {});
    await app.submit();
    await app.waitFor(find.text('Closed periods are not rewritten'));

    app.server.commandRefusal = (
      'invalidPayload',
      const {'field': 'payload.reason'},
    );
    await app.submit();
    await app.waitFor(find.text('A reason has at most 1,000 characters.'));
    expect(find.text('3000'), findsOneWidget);
  });

  testApp('another payout day: the next payout keeps its date', (
    tester,
    app,
  ) async {
    await openPlan(app);
    await app.tap(find.text('Payout day'));
    await app.waitFor(find.byType(ScheduleScreen));
    expect(find.text('Nothing has changed yet.'), findsOneWidget);
    expect(find.textContaining('stays'), findsNothing);

    await app.tap(find.text('the 15th'));
    await tester.pumpAndSettle();
    await app.tap(dayOf(31));
    await tester.pumpAndSettle();
    // February has 28 days.
    expect(find.text('Jan 15, 2027 stays, then Feb 28, 2027'), findsOneWidget);
    await expectTogether(
      tester,
      'Reason',
      'Jan 15, 2027 stays, then Feb 28, 2027',
    );
    await tester.enterText(app.field('Reason'), 'New employer');
    await tester.pump();
    await app.submit();

    await app.waitFor(find.text('the 31st, Card'));
    expect(payload(app), {
      'itemId': schedule,
      'data': {'type': 'incomeSchedule', 'day': 31, 'accountId': card},
      'effectiveFrom': '2026-12-24',
      'reason': 'New employer',
    });
  });

  testApp('while a payout is delayed no other date is promised', (
    tester,
    app,
  ) async {
    await openPlan(app, edit: (feed) => withForecast(feed, delayed: true));
    await app.tap(find.text('Payout day'));
    await app.waitFor(find.byType(ScheduleScreen));
    await app.tap(find.text('the 15th'));
    await tester.pumpAndSettle();
    await app.tap(dayOf(10));
    await tester.pumpAndSettle();

    expect(find.text('Dec 15 stays'), findsOneWidget);
  });
}
