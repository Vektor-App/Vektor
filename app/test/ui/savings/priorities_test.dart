import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vektor_app/src/ui/savings/priorities_screen.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../support/app_harness.dart';
import '../../support/broken_words.dart';
import '../../support/forecast.dart';
import '../../support/savings.dart';
import '../plan/plan_support.dart' show loseAnswer, payloadOf, type;
import 'savings_support.dart';

void main() {
  late SavingsIds ids;

  List<PriorityRef> usual() => [
    PriorityRef.payments,
    PriorityRef.everyday,
    PriorityRef.events,
    PriorityRef.line,
    PriorityRef.cushion,
    PriorityRef.goal(ids.trip),
    PriorityRef.goal(ids.laptop),
  ];

  /// [usual] with the last two the other way round.
  List<PriorityRef> laptopFirst() => [
    ...usual().take(5),
    PriorityRef.goal(ids.laptop),
    PriorityRef.goal(ids.trip),
  ];

  Future<void> openPriorities(
    AppHarness app, {
    List<PriorityRef> Function()? saved,
    Locale locale = const Locale('en'),
    Size size = const Size(390, 1200),
    double textScale = 1,
    Brightness brightness = Brightness.light,
  }) async {
    ids = addSavings(app);
    app.server.editFeed = (feed) =>
        withSavings(withForecast(feed), viewsOf(ids));
    if (saved != null) app.server.addPlanVersion(Priorities(saved()));
    await openSavings(
      app,
      locale: locale,
      size: size,
      textScale: textScale,
      brightness: brightness,
    );
    await app.tap(find.byIcon(Icons.article_outlined));
    await app.tap(
      find.text(
        locale.languageCode == 'ru'
            ? 'Порядок приоритетов'
            : 'Order of priorities',
      ),
    );
    await app.waitFor(find.byType(PrioritiesScreen));
    await app.waitFor(find.byIcon(Icons.drag_indicator_rounded));
  }

  List<String> names(AppHarness app) => [
    for (final text in app.tester.widgetList<Text>(find.byType(Text)))
      if (RegExp(r'^\d\. ').hasMatch(text.data ?? '')) text.data!,
  ];

  Map<String, Object?> json(List<PriorityRef> order) =>
      Priorities(order).toJson();

  testApp('UC-6.6: the first order is saved with the buttons', (
    tester,
    app,
  ) async {
    await openPriorities(app);
    expect(names(app), [
      '1. Mandatory payments',
      '2. Everyday spending',
      '3. Yearly events',
      '4. For people and the unexpected',
      '5. Emergency cushion',
      '6. Summer trip',
      '7. Laptop',
    ]);
    expect(find.text('880.00'), findsOneWidget);
    expect(find.text('by date'), findsOneWidget);
    expect(find.text('Nothing has changed yet.'), findsOneWidget);
    expect(app.canSubmit, isFalse);
    IconButton button(String tooltip) => tester.widget(
      find.ancestor(
        of: find.byTooltip(tooltip),
        matching: find.byType(IconButton),
      ),
    );
    expect(button('Move Mandatory payments up').onPressed, isNull);
    expect(button('Move Laptop down').onPressed, isNull);

    await app.tap(find.byTooltip('Move Laptop up'));
    expect(names(app).last, '7. Summer trip');
    expect(tester.takeAnnouncements().single.message, 'Laptop: place 6 of 7');
    await app.submit();
    await app.waitFor(find.text('The order is saved'));

    expect(payloadOf(app)['data'], json(laptopFirst()));
    expect(find.byType(PrioritiesScreen), findsNothing);
  });

  testApp('a line is dragged to another place', (tester, app) async {
    await openPriorities(app);
    final handles = find.byIcon(Icons.drag_indicator_rounded);
    await tester.ensureVisible(handles.last);
    await tester.pumpAndSettle();
    final row = tester.getCenter(handles.last);
    final step = (tester.getCenter(handles.at(4)) - row) / 10;
    final drag = await tester.startGesture(row);

    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 50));
      await drag.moveBy(step);
    }

    await tester.pump(const Duration(milliseconds: 300));
    await drag.up();
    await tester.pumpAndSettle();

    expect(names(app).sublist(4), [
      '5. Laptop',
      '6. Emergency cushion',
      '7. Summer trip',
    ]);
  });

  testApp('a swipe over the names scrolls the screen', (tester, app) async {
    await openPriorities(app, size: const Size(320, 480));
    final name = find.text('3. Yearly events');
    await tester.ensureVisible(name);
    await tester.pumpAndSettle();
    final before = tester.getTopLeft(name).dy;
    await tester.drag(name, const Offset(0, -80));
    await tester.pumpAndSettle();

    expect(tester.getTopLeft(name).dy, lessThan(before));
    expect(names(app)[2], '3. Yearly events');
  });

  testApp('a change of the order says why, and the history has it', (
    tester,
    app,
  ) async {
    await openPriorities(app, saved: usual);
    expect(find.text('Reason'), findsNothing);
    await app.tap(find.byTooltip('Move Laptop up'));
    expect(app.canSubmit, isFalse);
    await type(app, {'Reason': 'Needed for work'});
    await app.submit();
    await app.waitFor(find.text('The order is saved'));

    expect(payloadOf(app)['data'], json(laptopFirst()));
    expect(payloadOf(app)['reason'], 'Needed for work');
    expect(payloadOf(app)['effectiveFrom'], '2027-01-15');

    // The order that is shown next is the one that was saved.
    await app.tap(find.text('Order of priorities'));
    await app.waitFor(find.byType(PrioritiesScreen));
    await app.waitFor(find.text('7. Summer trip'));
    expect(names(app).last, '7. Summer trip');
    await app.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    await app.tap(find.text('Plan history'));
    await app.waitFor(find.text('Order of priorities'));
    await app.waitFor(
      find.textContaining('Emergency cushion, Laptop, Summer trip'),
    );
  });

  testApp('a new goal goes to the end, one that is gone is left out', (
    tester,
    app,
  ) async {
    await openPriorities(
      app,
      saved: () => [
        PriorityRef.goal(ids.laptop),
        const PriorityRef.goal('00000000-0000-4000-a000-000000000099'),
        PriorityRef.payments,
      ],
    );

    expect(names(app), [
      '1. Laptop',
      '2. Mandatory payments',
      '3. Everyday spending',
      '4. Yearly events',
      '5. For people and the unexpected',
      '6. Emergency cushion',
      '7. Summer trip',
    ]);
  });

  testApp('it says when the order matters', (tester, app) async {
    await openPriorities(app);

    expect(
      find.text('While there is enough money, the order changes nothing'),
      findsOneWidget,
    );
    expect(
      find.text(
        'When a payout is short, you will be offered to cut amounts from the '
        'end of the list, such as contributions to savings pots. Mandatory '
        'payments are not cut.',
      ),
      findsOneWidget,
    );
  });

  /// Another device puts the cushion first.
  void changeElsewhere(AppHarness app, String? item) => app.server
    ..addPlanVersion(
      Priorities([
        PriorityRef.cushion,
        for (final ref in usual())
          if (ref != PriorityRef.cushion) ref,
      ]),
      itemId: item,
      reason: 'Safer',
    )
    ..change();

  for (final keepsMine in [true, false]) {
    testApp('two devices change the order, mine stays: $keepsMine', (
      tester,
      app,
    ) async {
      await openPriorities(app, saved: usual);
      final item = app.server.planVersions.last['item_id']! as String;
      await app.tap(find.byTooltip('Move Laptop up'));
      await type(app, {'Reason': 'Needed for work'});
      changeElsewhere(app, item);
      await app.waitFor(find.text('The order was changed on another device'));
      expect(app.canSubmit, isFalse);
      expect(names(app)[5], '6. Laptop');
      expect(
        find.text(
          'There: 1. Emergency cushion, 2. Mandatory payments, '
          '3. Everyday spending, 4. Yearly events, '
          '5. For people and the unexpected, 6. Summer trip, 7. Laptop',
        ),
        findsOneWidget,
      );

      if (keepsMine) {
        await app.tap(find.text('Keep mine'));
        await app.submit();
        await app.waitFor(find.text('The order is saved'));
        expect(payloadOf(app)['data'], json(laptopFirst()));
      } else {
        await app.tap(find.text('Take that order'));
        expect(names(app).first, '1. Emergency cushion');
        expect(find.text('Nothing has changed yet.'), findsOneWidget);
      }
    });
  }

  testApp('two devices save the first order at once', (tester, app) async {
    await openPriorities(app);
    await app.tap(find.byTooltip('Move Laptop up'));
    app.server.commandRefusal = (
      'invalidPayload',
      const {'field': 'payload.kind'},
    );
    await app.submit();
    await app.waitFor(
      find.text(
        'Another device has just saved an order. It will be here in a moment.',
      ),
    );

    app.server.commandRefusal = null;
    changeElsewhere(app, null);
    await app.waitFor(find.text('The order was changed on another device'));
    await app.tap(find.text('Keep mine'));
    await type(app, {'Reason': 'Needed for work'});
    await app.submit();
    await app.waitFor(find.text('The order is saved'));

    expect(payloadOf(app)['reason'], 'Needed for work');
  });

  for (final isFirst in [true, false]) {
    testApp('a lost answer does not save it twice, first: $isFirst', (
      tester,
      app,
    ) async {
      await openPriorities(app, saved: isFirst ? null : usual);
      await app.tap(find.byTooltip('Move Laptop up'));
      if (!isFirst) await type(app, {'Reason': 'Needed for work'});
      loseAnswer(app);
      await app.submit();
      await app.waitFor(find.text('Server unavailable'));
      expect(app.canSubmit, isTrue);

      app.server.losesSync = false;
      await app.submit();
      await app.waitFor(find.text('The order is saved'));

      expect(app.server.applied, hasLength(1));
    });
  }

  testApp('a lost answer whose order comes says that it is saved', (
    tester,
    app,
  ) async {
    await openPriorities(app, saved: usual);
    await app.tap(find.byTooltip('Move Laptop up'));
    await type(app, {'Reason': 'Needed for work'});
    app.server.losesAnswerTo = 'POST /v1/commands';
    await app.submit();

    await app.waitFor(find.text('The order is saved'));
    expect(find.text('Order of priorities'), findsOneWidget);
  });

  for (final (locale, brightness) in [
    (const Locale('en'), Brightness.light),
    (const Locale('ru'), Brightness.dark),
  ]) {
    testApp('the order fits a small phone with large letters: $locale', (
      tester,
      app,
    ) async {
      await loadNunito(tester);
      await openPriorities(
        app,
        saved: usual,
        locale: locale,
        size: const Size(320, 480),
        textScale: 2,
        brightness: brightness,
      );
      await tester.scrollUntilVisible(
        find.textContaining('Laptop'),
        100,
        scrollable: find.byType(Scrollable).first,
      );
      await app.tap(
        find.byTooltip(
          locale.languageCode == 'ru' ? 'Laptop: выше' : 'Move Laptop up',
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(brokenWords(tester), isEmpty);
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    });
  }
}
