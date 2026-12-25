import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vektor_app/src/ui/assign/assign_screen.dart';
import 'package:vektor_app/src/ui/choice_screen.dart';
import 'package:vektor_app/src/ui/history/transaction_screen.dart';
import 'package:vektor_app/src/ui/history/transaction_line.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../support/app_harness.dart';
import '../../support/fake_server.dart';
import '../../support/forecast.dart';
import '../savings/savings_support.dart';
import 'assign_support.dart' show addExpense;

/// A card with a yearly gift on December 28 and an insurance in June, and the
/// payments of the boiler, the internet and the gym, which has been paid.
typedef PlanIds = ({
  String card,
  String gift,
  String insurance,
  String boiler,
  String internet,
  String gym,
});

PlanIds addPlan(AppHarness app, {LocalDate? payout}) {
  final server = app.server;
  final card = server.addAccount('Card', minor: 98020);
  String event(String name, num amount, LocalDate date) =>
      server.addPlanVersion(
        YearlyEvent(
          name: name,
          amount: euros(amount),
          date: date,
          repeats: true,
        ),
        from: '2025-12-01',
      );
  String payment(String name, num amount, int day) => server.addPlanVersion(
    MandatoryPayment(
      name: name,
      amount: euros(amount),
      frequency: EveryPeriod(day),
      accountId: card,
    ),
  );
  final insurance = event('Car insurance', 420, LocalDate(2026, 6, 10));
  final ids = (
    card: card,
    gift: event('Birthday gift', 150, LocalDate(2025, 12, 28)),
    insurance: insurance,
    boiler: payment('Boiler', 120, 23),
    internet: payment('Internet', 40, 28),
    gym: payment('Gym', 30, 20),
  );
  if (payout != null) {
    server.addPlanVersion(IncomeSchedule(day: payout.day, accountId: card));
  }
  server.editFeed = (feed) => assignFeed(feed, ids, payout: payout);

  return ids;
}

/// The line has [lineLeft] of 300, the reserve 100.
FeedView assignFeed(
  FeedView feed,
  PlanIds ids, {
  num lineLeft = 180,
  LocalDate? payout,
  List<Suggestion> suggestions = const [],
  List<CoveredExpense> expenses = const [],
  Map<String, (PaymentMark, String?)> marks = const {},
  LocalDate? start,
}) {
  final all = withForecast(feed);
  final CurrentPeriodView(:kind, :balances) = all.current;
  PaymentView payment(String id, num amount, int day) {
    final (mark, transactionId) =
        marks[id] ??
        (id == ids.gym
            ? (PaymentMark.paid, ids.gym)
            : (PaymentMark.unpaid, null));

    return PaymentView(
      itemId: id,
      occurrence: LocalDate(2026, 12, day),
      amount: euros(amount),
      mark: mark,
      transactionId: transactionId,
    );
  }

  return FeedView(
    rev: all.rev,
    computedFor: all.computedFor,
    current: CurrentPeriodView(
      kind: kind,
      start: start ?? all.current.start,
      balances: balances,
      payments: [
        payment(ids.gym, 30, 20),
        payment(ids.boiler, 120, 23),
        payment(ids.internet, 40, 28),
      ],
      reserve: ReserveView(
        accountId: ids.card,
        amount: euros(100),
        line: euros(300),
        lineLeft: euros(lineLeft),
        expenses: expenses,
      ),
    ),
    canSpend: canSpendOf(
      all.canSpend.terms,
      payout: payout ?? all.canSpend.nextExpectedPayout,
    ),
    payouts: all.payouts,
    suggestions: suggestions,
  );
}

/// A transfer of 240 from the card to the savings that waits, with the other
/// account still to say. Gives both sides.
(String, String) addWhole(AppHarness app, SavingsIds ids) {
  final server = app.server;
  final [debit, credit] = [
    for (final (account, minor) in [(ids.card, -24000), (ids.pillow, 24000)])
      server.addTransaction(account, minor, columns: {'kind': 'large'}),
  ];
  final transfer = server.addTransfer(debit, const OwnTransfer());
  server.transfers[transfer] = {
    ...server.transfers[transfer]!,
    'credit_tx': credit,
    'assignment': null,
  };
  server
    ..transactions[credit]!['transfer_id'] = transfer
    ..addToReview(debit);

  return (debit, credit);
}

/// The labels of the choices, from the top.
List<String> optionsOf(WidgetTester tester) => [
  for (final option in tester.widgetList<ChoiceOption>(
    find.byType(ChoiceOption),
  ))
    option.label,
];

Future<void> openElse(AppHarness app) async {
  await app.tap(find.text('Something else'));
  await app.waitFor(find.byType(AssignScreen));
  await app.settle();
}

/// The same from the screen of a transaction, when it has read the plan.
Future<void> openChange(AppHarness app) async {
  final button = find.widgetWithText(TextButton, 'Change what it was');
  await app.waitUntil(
    () =>
        button.evaluate().isNotEmpty &&
        app.tester.widget<TextButton>(button).enabled,
    reason: 'the button',
  );
  await app.tap(button);
  await app.waitFor(find.byType(AssignScreen));
  await app.tester.pumpAndSettle();
}

/// The screen of the transaction of [amount], from its account.
Future<void> openTransactionOf(
  AppHarness app,
  String account,
  String amount,
) async {
  await openSavings(app, isFeed: true);
  await app.waitFor(find.text(account));
  await app.tap(find.text(account).last);
  final line = find.widgetWithText(TransactionLine, amount);
  await app.waitFor(line);
  await app.tap(line);
  await app.waitFor(find.byType(TransactionScreen));
  await app.settle();
}

/// Every screen of the question, with an expense of 240 on the card.
Future<void> walkAssign(
  AppHarness app, {
  required bool isRussian,
  required Future<void> Function(String state) check,
  Size size = const Size(320, 640),
  double textScale = 2,
  Brightness brightness = Brightness.light,
}) async {
  String text(String en, String ru) => isRussian ? ru : en;
  Future<void> tap(String en, String ru) async {
    await app.tap(find.text(text(en, ru)));
    await app.settle();
    await app.tester.pumpAndSettle();
  }

  Future<void> back() async {
    await app.tap(find.byTooltip(text('Back', 'Назад')));
    await app.tester.pumpAndSettle();
  }

  final ids = addPlan(app);
  app.server.addAccount(text('Cash', 'Наличные'));
  addExpense(app, ids.card, -24000);
  await openSavings(
    app,
    isFeed: true,
    locale: Locale(isRussian ? 'ru' : 'en'),
    size: size,
    textScale: textScale,
    brightness: brightness,
  );
  await app.tap(find.byIcon(Icons.inbox_outlined).last);
  await app.waitFor(find.text(text('Something else', 'Что-то другое')));
  await app.settle();
  await check('the card');

  await tap('Something else', 'Что-то другое');
  await app.waitFor(find.byType(AssignScreen));
  await check('the question');
  await tap('People / unexpected', 'Люди и непредвиденное');
  await check('for people');

  await tap('Yearly event', 'Событие года');
  await tap('Birthday gift', 'Birthday gift');
  await check('the event');
  await back();

  await tap('Mandatory payment', 'Обязательный платёж');
  await tap('Boiler', 'Boiler');
  await check('the payment');
  await back();

  await tap('Between own accounts', 'Между своими счетами');
  await check('the other side');
  await back();

  app.server.commandRefusal = ('invalidPayload', const {});
  await app.submit();
  await app.waitFor(
    find.text(text('It could not be saved', 'Не получилось сохранить')),
  );
  await check('refused');

  app.server.commandRefusal = null;
  await app.submit();
  await app.waitFor(find.byIcon(Icons.check_rounded));
  await app.settle();
  await check('decided');
}
