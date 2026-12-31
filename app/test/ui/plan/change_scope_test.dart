import 'package:flutter_test/flutter_test.dart' hide Skip;
import 'package:material_ui/material_ui.dart' hide Chip;
import 'package:vektor_app/l10n/app_localizations.dart';
import 'package:vektor_app/src/ui/chip.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../support/app_harness.dart';
import '../../support/broken_words.dart';
import '../../support/forecast.dart';
import 'one_off_support.dart';
import 'plan_support.dart' show type;

const _line = 'For people and the unexpected';

Finder _chosen(String label) => find.byWidgetPredicate(
  (widget) => widget is Chip && widget.label == label && widget.isSelected,
);

void main() {
  for (final (name, isPot, once, always, amount) in [
    ('Everyday spending', false, _period, _next, 'For each period'),
    (_line, false, _period, _next, 'For each period'),
    ('Gym', false, _period, _next, 'Amount'),
    ('Birthday gift', false, _time, 'In the plan', 'Expected amount'),
    ('Laptop', true, _period, _next, 'How much you need'),
    ('Emergency cushion', true, _period, _next, 'Size'),
  ]) {
    testApp('S-11 "$name": what to change is asked before the amount', (
      tester,
      app,
    ) async {
      await openOneOffs(app);
      await (isPot ? openPotItem : openPlanItem)(app, name);

      // Nothing is chosen for the user.
      expect(_chosen(once), findsNothing);
      expect(_chosen(always), findsNothing);
      expect(find.byType(TextField), findsNothing);
      expect(find.byType(FilledButton), findsNothing);

      await app.tap(find.text(always));
      await app.waitFor(app.field(amount));
      expect(_chosen(always), findsOneWidget);
      expect(app.field('Reason'), findsOneWidget);

      await app.tap(find.text(once));
      await app.waitFor(app.field('Reason, if you like'));
      expect(_chosen(once), findsOneWidget);
      expect(app.field('Reason'), findsNothing);
      expect(find.text('Another amount'), isPot ? findsOneWidget : anything);
    });
  }

  for (final (name, isPot, once, amount) in [
    ('Everyday spending', false, _period, 'For each period'),
    (_line, false, _period, 'For each period'),
    ('Gym', false, _period, 'Amount'),
    ('Birthday gift', false, _time, 'Expected amount'),
    ('Laptop', true, _period, 'With each payout'),
    ('Emergency cushion', true, _period, 'With each payout'),
  ]) {
    testApp(
      'S-11 "$name": the typed amount stays when the other one is chosen',
      (tester, app) async {
        await openOneOffs(app);
        await (isPot ? openPotItem : openPlanItem)(app, name);
        Future<void> openOnce() async {
          await app.tap(find.text(once));
          await app.waitFor(app.field('Reason, if you like'));
          if (once == _time) await app.tap(find.text('Another amount'));
        }

        String shown(String label) =>
            tester.widget<TextField>(app.field(label)).controller!.text;

        await openOnce();
        await type(app, {'Amount': '123'});
        await app.tap(find.text(_next));
        await app.waitFor(app.field('Reason'));
        expect(shown(amount), '123');

        await type(app, {amount: '77'});
        await openOnce();
        expect(shown('Amount'), '77');
        expect(find.text('Nothing has changed yet.'), findsNothing);
        expect(app.canSubmit, isTrue);
      },
    );
  }

  for (final index in [0, 1]) {
    testApp('S-5c S-6b the amount of a hint is one for the plan, nothing is '
        'asked (${['everyday', 'line'][index]})', (tester, app) async {
      await openOneOffs(
        app,
        before: (ids) {
          final usual = app.server.editFeed!;
          final hint = Hint(amount: euros(870), periods: 3);
          app.server.editFeed = (feed) {
            final view = usual(feed);

            return FeedView(
              rev: view.rev,
              computedFor: view.computedFor,
              current: view.current,
              canSpend: view.canSpend,
              payouts: view.payouts,
              savings: view.savings,
              hints: HintsView(everyday: hint, line: hint),
            );
          };
        },
      );
      await app.tap(find.byIcon(Icons.article_outlined));
      await app.waitFor(find.text('Use it as the new amount'));
      await app.tap(find.text('Use it as the new amount').at(index));
      await app.waitFor(find.text('Change of the plan'));
      expect(find.text('What to change?'), findsNothing);
      expect(
        tester.widget<TextField>(app.field('For each period')).controller!.text,
        '870.00',
      );
    });
  }

  testApp('S-11 a payment with two days in the period asks which one', (
    tester,
    app,
  ) async {
    final ids = await openOneOffs(
      app,
      before: (ids) {
        final usual = app.server.editFeed!;
        app.server.editFeed = (feed) {
          final view = usual(feed);
          final CurrentPeriodView(:payments, :kind, :start) = view.current;

          return FeedView(
            rev: view.rev,
            computedFor: view.computedFor,
            current: CurrentPeriodView(
              kind: kind,
              start: start,
              payments: [
                ...payments,
                PaymentView(
                  itemId: ids.gym,
                  occurrence: LocalDate(2027, 1, 4),
                  amount: euros(40),
                  mark: PaymentMark.unpaid,
                ),
                PaymentView(
                  itemId: ids.gym,
                  occurrence: LocalDate(2027, 1, 6),
                  amount: euros(40),
                  mark: PaymentMark.paid,
                ),
              ],
            ),
            canSpend: view.canSpend,
            payouts: view.payouts,
          );
        };
      },
    );
    await openPlanItem(app, 'Gym');
    expect(find.text('Only Dec 28'), findsOneWidget);
    expect(find.text('Only Jan 6, 2027'), findsNothing);
    expect(find.text(_period), findsNothing);

    await app.tap(find.text('Only Jan 4, 2027'));
    await app.waitFor(find.text('The plan does not change'));
    await type(app, {'Amount': '55'});
    await app.submit();
    await app.waitFor(find.text('Saved, only for this period'));
    expect(app.server.applied.single['payload'], {
      'periodId': ids.period,
      'item': ItemRef(ids.gym, LocalDate(2027, 1, 4)).toJson(),
      'change': SetAmount(euros(55)).toJson(),
    });
  });

  for (final (change, text) in <(DeviationChange, String)>[
    (MoveDate(LocalDate(2027, 1, 20)), 'This time it is moved to Jan 20, 2027'),
    (const Skip(), 'This time it is skipped'),
  ]) {
    testApp('S-11 an event with another fate this time: "$text"', (
      tester,
      app,
    ) async {
      await openOneOffs(
        app,
        before: (ids) => app.server.setDeviation(
          ids.period,
          ItemRef(ids.gift, giftDay),
          change,
        ),
      );
      await openPlanItem(app, 'Birthday gift');
      expect(find.text(text), findsOneWidget);

      await app.tap(find.text('In the plan'));
      await app.waitFor(app.field('Expected amount'));
      expect(find.text(text), findsOneWidget);
      expect(
        find.text('It is subtracted in this period, before the next payout.'),
        findsNothing,
      );

      await app.tap(find.text('Show it'));
      await app.waitFor(app.field('Reason, if you like'));
      expect(_chosen(_time), findsOneWidget);
      expect(find.text(text), findsNothing);
    });
  }

  testApp('S-11 an event as in the plan says where it is subtracted', (
    tester,
    app,
  ) async {
    await openOneOffs(app);
    await openPlanItem(app, 'Birthday gift');
    await app.tap(find.text('In the plan'));
    await app.waitFor(
      find.text('It is subtracted in this period, before the next payout.'),
    );
    expect(find.textContaining('This time it is'), findsNothing);
  });

  testApp('S-11d the page of a pot says how its contribution differs from the '
      'plan', (tester, app) async {
    await openOneOffs(
      app,
      before: (ids) => app.server
        ..setDeviation(ids.period, ItemRef(ids.laptop), const Skip())
        ..setDeviation(ids.period, ItemRef(ids.cushion), SetAmount(euros(200))),
    );
    await app.tap(find.text('Savings'));
    await app.tap(find.text('Laptop'));
    await app.waitFor(find.text('skipped'));
    expect(find.text('In the plan'), findsOneWidget);
    expect(find.text('100.00'), findsOneWidget);

    await app.tap(find.byTooltip('Back'));
    await app.tap(find.text('Emergency cushion'));
    await app.waitFor(find.textContaining('200.00, '));
    expect(find.text('250.00'), findsOneWidget);

    await app.tap(find.byTooltip('Back'));
    await app.tap(find.text('Summer trip'));
    await app.waitFor(find.text('Record the transfer'));
    expect(find.text('In the plan'), findsNothing);
  });

  testApp('S-11d what is skipped or moved away is still in the breakdown', (
    tester,
    app,
  ) async {
    await openOneOffs(
      app,
      before: (ids) => app.server
        ..setDeviation(ids.period, ItemRef(ids.laptop), const Skip())
        ..setDeviation(
          ids.period,
          ItemRef(ids.gift, giftDay),
          MoveDate(LocalDate(2027, 1, 20)),
        )
        ..setDeviation(ids.period, ItemRef(ids.cushion), SetAmount(euros(200)))
        ..setDeviation(
          ids.period,
          ItemRef(ids.everyday),
          SetAmount(euros(800)),
        ),
    );
    await openBreakdown(app);
    await app.waitFor(find.text('Not subtracted in this period'));
    expect(find.text('skipped in this period'), findsOneWidget);
    expect(find.text('moved to Jan 20, 2027'), findsOneWidget);
    expect(find.text('Everyday spending'), findsNothing);
    // It is subtracted, only less.
    expect(find.text('in this period 200.00'), findsNothing);

    await app.tap(find.text('Birthday gift'));
    await app.waitFor(find.text('Moved from Jan 9, 2027 to Jan 20, 2027'));
    await app.tap(find.byTooltip('Back'));
    await app.waitFor(find.text('Laptop').hitTestable());
    await app.tap(find.text('Laptop'));
    await app.waitFor(find.text('Record the transfer'));
  });

  testApp('S-9 nothing is said about it when all is as in the plan', (
    tester,
    app,
  ) async {
    await openOneOffs(app);
    await openBreakdown(app);
    await app.waitFor(find.text('Birthday gift'));
    expect(find.text('Not subtracted in this period'), findsNothing);
  });

  for (final language in ['en', 'ru', 'uk']) {
    testApp('$language: the question fits a small phone in a large font', (
      tester,
      app,
    ) async {
      final texts = lookupAppLocalizations(Locale(language));
      await openOneOffs(
        app,
        locale: Locale(language),
        size: const Size(320, 690),
        textScale: 2,
        before: (ids) => app.server.setDeviation(
          ids.period,
          ItemRef(ids.gift, giftDay),
          MoveDate(LocalDate(2027, 1, 20)),
        ),
      );
      await app.tap(find.byIcon(Icons.article_outlined));
      await app.tap(find.text('Birthday gift'));
      await app.waitFor(find.text(texts.scopeWhat));
      await loadNunito(tester);
      await tester.pumpAndSettle();
      expect(brokenWords(tester), isEmpty);
    });
  }
}

const _period = 'Only for this period';
const _next = 'In the plan';
const _time = 'Only this time';
