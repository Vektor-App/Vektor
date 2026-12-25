import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vektor_app/src/local/original_notification.dart';
import 'package:vektor_app/src/ui/entry/entry_screen.dart';
import 'package:vektor_app/src/ui/refusal_block.dart';
import 'package:vektor_app/src/ui/review/unrecognized_card.dart';
import 'package:vektor_app/src/ui/templates/template_screen.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../support/app_harness.dart';
import '../../support/broken_words.dart';
import '../entry/entry_support.dart';
import '../templates/templates_support.dart';
import 'review_support.dart';

const _ref = '00000000-0000-4000-a009-000000000001';
const _elsewhere = (
  id: 'c56a4180-65aa-42ec-a945-5fd21dec0599',
  name: 'Android phone',
);

void main() {
  const create = 'Create a template from this text';
  const enter = 'Enter manually instead';

  Future<void> keepText(AppHarness app, String text) => app.act(
    () => app.session.db.saveOriginal(
      OriginalNotification(
        sourceRef: _ref,
        package: 'com.bank',
        key: 'key',
        text: text,
        postedAt: DateTime.utc(2026, 12, 24, 10),
        isRecognized: false,
      ),
      UpdateSettings(app.session.data.newCommandId()),
    ),
  );

  /// The queue with one notification. Its id.
  Future<String> open(
    AppHarness app, {
    String? text,
    String reason = 'notParsed',
    ({String id, String name})? device,
  }) async {
    await openFeed(app);
    if (text != null) await keepText(app, text);
    final id = app.server.addUnrecognized(_ref, reason: reason, device: device);
    app.server
      ..applied.clear()
      ..change();
    await openReviewTab(app);
    await app.waitFor(find.byType(UnrecognizedCard));
    await app.settle();

    return id;
  }

  Map<String, Object?> payload(AppHarness app) =>
      app.server.applied.single['payload']! as Map<String, Object?>;

  group('S-1j a notification of another device', () {
    testApp('has no text, but the name of this device', (tester, app) async {
      await open(app, device: _elsewhere);

      expect(find.text('1 thing to review'), findsOneWidget);
      expect(find.textContaining('in your balances'), findsNothing);
      expect(find.text('Unrecognized notification'), findsOneWidget);
      expect(find.text('com.bank, today 11:00'), findsOneWidget);
      expect(find.text('Text on device Android phone'), findsOneWidget);
      expect(find.text(create), findsNothing);
      expect(find.text('Not bound to an account'), findsNothing);
      expect(find.text('Dismiss'), findsOneWidget);
      expect(find.text(enter), findsOneWidget);
    });

    testApp('has the name of the app there', (tester, app) async {
      await openFeed(app);
      app.server
        ..addSource('com.bank', deviceId: _elsewhere.id, appLabel: 'My bank')
        ..addUnrecognized(_ref, device: _elsewhere, reason: 'unbound')
        ..change();
      await openReviewTab(app);
      await app.waitFor(find.text('My bank, today 11:00'));

      expect(find.text('Not bound to an account'), findsOneWidget);
    });
  });

  testApp('a text that is not kept any more is not on another device', (
    tester,
    app,
  ) async {
    await open(app);

    expect(
      find.text('The text is not on this device any more.'),
      findsOneWidget,
    );
    expect(find.text(create), findsNothing);
  });

  testApp('S-15d a dismissed one is gone, nothing is recorded', (
    tester,
    app,
  ) async {
    final id = await open(app, device: _elsewhere);
    await app.tap(find.text('Dismiss'));
    await app.waitFor(find.text('Dismissed, nothing is recorded'));

    expect(app.server.applied.single['type'], 'dismissUnrecognized');
    expect(payload(app), {'reviewItemId': id});
    expect(find.byType(UnrecognizedCard), findsNothing);
    expect(find.text('Nothing to review'), findsOneWidget);
  });

  testApp('a refused dismissal says so on the card', (tester, app) async {
    await open(app, device: _elsewhere);
    app.server.commandRefusal = ('notFound', const {});
    await app.tap(find.text('Dismiss'));
    await app.waitFor(find.byType(RefusalBlock));

    expect(find.byType(UnrecognizedCard), findsOneWidget);
    app.server.commandRefusal = null;
    await app.tap(find.text('Dismiss'));
    await app.waitFor(find.text('Dismissed, nothing is recorded'));
  });

  group('S-15d one that is entered by hand', () {
    testApp('is gone after it is saved', (tester, app) async {
      final id = await open(app, device: _elsewhere);
      await app.tap(find.text(enter));
      await app.waitFor(find.byType(EntryScreen));
      await app.waitFor(app.field('Amount'));
      await tester.enterText(app.field('Amount'), '23.60');
      await tester.pumpAndSettle();
      await app.submit();
      await app.waitFor(find.text('Entered by hand'));
      await app.waitUntil(() => app.server.applied.isNotEmpty);

      expect(payload(app)['replacesReviewItemId'], id);
      expect(payload(app)['occurredAt'], '2026-12-24T10:00:00.000Z');
      expect(find.byType(UnrecognizedCard), findsNothing);
    });

    testApp('still waits when nothing was saved', (tester, app) async {
      await open(app, device: _elsewhere);
      await app.tap(find.text(enter));
      await app.waitFor(find.byType(EntryScreen));
      await app.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();

      expect(find.byType(UnrecognizedCard), findsOneWidget);
      expect(find.text('Entered by hand'), findsNothing);
    });

    testApp('does not wait without a connection either', (tester, app) async {
      await open(app, device: _elsewhere);
      await app.goOffline();
      await app.settle();
      expect(
        tester
            .widget<TextButton>(find.widgetWithText(TextButton, 'Dismiss'))
            .onPressed,
        isNull,
      );
      await app.tap(find.text(enter));
      await app.waitFor(find.byType(EntryScreen));
      await app.waitFor(app.field('Amount'));
      await tester.enterText(app.field('Amount'), '23.60');
      await tester.pumpAndSettle();
      await app.submit();
      await app.waitFor(find.text('Entered by hand'));

      expect(app.server.applied, isEmpty);
      expect(find.byType(UnrecognizedCard), findsNothing);
      expect(find.textContaining('thing to review'), findsNothing);
    });

    testApp('begins with the account of the app', (tester, app) async {
      final (:card, :cash, savings: _) = await openFeed(app);
      app.server
        ..addSource('com.bank', deviceId: _elsewhere.id, accountId: cash)
        ..addUnrecognized(_ref, device: _elsewhere)
        ..change();
      await openReviewTab(app);
      await app.waitFor(find.byType(UnrecognizedCard));
      await app.tap(find.text(enter));
      await app.waitFor(find.byType(EntryScreen));

      expect(card, isNot(cash));
      expect(
        tester.widget<EntryScreen>(find.byType(EntryScreen)).account.id,
        cash,
      );
    });
  });

  testApp('the text on this device becomes a template', (tester, app) async {
    await open(app, text: purchase);
    expect(find.text(purchase), findsOneWidget);
    expect(find.text('The text is only on this device.'), findsOneWidget);
    expect(find.textContaining('Text on device'), findsNothing);

    await app.tap(find.text(create));
    await app.waitFor(find.byType(TemplateScreen));
    await app.waitFor(find.text('-23.60'));
    expect(
      tester.widget<TemplateScreen>(find.byType(TemplateScreen)).id,
      isNull,
    );
  });

  testApp('the text goes to the template that did not read it', (
    tester,
    app,
  ) async {
    await openFeed(app);
    const text = 'Shopping 45.00 EUR at SPICE HOUSE';
    await keepText(app, text);
    final id = app.server.addTemplate(templateOf(purchase));
    app.server
      ..addSource(
        'com.bank',
        deviceId: app.session.deviceId.value,
        appLabel: 'My bank',
        templateId: id,
      )
      ..addUnrecognized(_ref)
      ..change();
    await openReviewTab(app);
    await app.tap(find.text('Correct the template'));
    await app.waitFor(find.byType(TemplateScreen));
    await app.waitFor(find.text(text));

    expect(tester.widget<TemplateScreen>(find.byType(TemplateScreen)).id, id);
  });

  for (final (language, brightness) in [
    ('en', Brightness.light),
    ('ru', Brightness.dark),
  ]) {
    testApp('it fits a small phone with large letters: $language', (
      tester,
      app,
    ) async {
      await loadNunito(tester);
      app.server.addAccount('Card');
      await app.show(
        locale: Locale(language),
        size: const Size(320, 640),
        textScale: 2,
        brightness: brightness,
      );
      await app.signIn();
      await keepText(app, purchase);
      app.server
        ..addUnrecognized(_ref, reason: 'unbound')
        ..change();
      await openReviewTab(app);
      await app.waitFor(find.byType(UnrecognizedCard));
      await app.settle();
      await tester.pumpAndSettle();

      Future<void> check(String state) async {
        expect(tester.takeException(), isNull, reason: state);
        expect(brokenWords(tester), isEmpty, reason: state);
        for (final guideline in [
          textContrastGuideline,
          labeledTapTargetGuideline,
          iOSTapTargetGuideline,
        ]) {
          await expectLater(tester, meetsGuideline(guideline), reason: state);
        }
      }

      await check('the card');
      final dismiss = language == 'ru' ? 'Отклонить' : 'Dismiss';
      await tester.ensureVisible(find.text(dismiss));
      await tester.pumpAndSettle();
      await check('its buttons');
      await app.tap(find.text(dismiss));
      await app.waitFor(find.byType(UnrecognizedDone));
      await tester.pumpAndSettle();
      await check('dismissed');
    });
  }
}
