import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vektor_app/l10n/app_localizations.dart';
import 'package:vektor_app/src/local/original_notification.dart';
import 'package:vektor_app/src/ui/entry/entry_screen.dart';
import 'package:vektor_app/src/ui/refusal_block.dart';
import 'package:vektor_app/src/ui/review/dismiss_screen.dart';
import 'package:vektor_app/src/ui/review/unrecognized_card.dart';
import 'package:vektor_app/src/ui/templates/rerun_screen.dart';
import 'package:vektor_app/src/ui/templates/template_screen.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../support/app_harness.dart';
import '../../support/broken_words.dart';
import '../../support/contrast.dart';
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
  const nothing = 'Nothing will be recorded. This cannot be undone.';
  const run = 'Save and run again';

  /// Without the command that goes with it.
  Future<void> keepText(AppHarness app, String text) => app.act(() async {
    final db = app.session.db;

    await db.saveOriginal(
      OriginalNotification(
        sourceRef: _ref,
        package: 'com.bank',
        key: 'key',
        text: text,
        postedAt: DateTime.utc(2026, 12, 24, 10),
        isRecognized: false,
      ),
      UpdateSettings(app.session.data.newCommandId()),
    );
    await db.delete(db.outbox).go();
  });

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
    // Until the original is read, the card says nothing about its text.
    await app.waitFor(
      find.descendant(
        of: find.byType(UnrecognizedCard),
        matching: find.textContaining(
          RegExp(r'on this device|^Text on device|этом устройстве|^Текст на'),
        ),
      ),
    );
    await app.settle();

    return id;
  }

  Future<void> dismiss(AppHarness app) async {
    await app.tap(find.text('Dismiss'));
    await app.waitFor(find.text('Dismiss the notification?'));
    await submit(app);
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
      expect(find.textContaining('Not bound to an account'), findsNothing);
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

      expect(find.textContaining('Not bound to an account'), findsOneWidget);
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
    await app.waitFor(find.text('Dismiss the notification?'));
    await tester.pumpAndSettle();
    expect(find.text(nothing), findsOneWidget);
    expect(find.text('com.bank, today 11:00'), findsOneWidget);
    expect(app.server.applied, isEmpty);

    // Not yet.
    await app.tap(find.text('Keep'));
    await tester.pumpAndSettle();
    expect(find.byType(UnrecognizedCard), findsOneWidget);
    expect(app.server.applied, isEmpty);

    await dismiss(app);
    await app.waitFor(find.text('Dismissed, nothing is recorded'));

    expect(app.server.applied.single['type'], 'dismissUnrecognized');
    expect(payload(app), {'reviewItemId': id});
    expect(find.byType(UnrecognizedCard), findsNothing);
    expect(find.text('Nothing to review'), findsOneWidget);
  });

  testApp('one that was only looked at says nothing when it goes', (
    tester,
    app,
  ) async {
    final id = await open(app, device: _elsewhere);
    await app.tap(find.text('Dismiss'));
    await app.waitFor(find.byType(DismissScreen));
    await tester.pumpAndSettle();
    await app.tap(find.text('Keep'));
    await tester.pumpAndSettle();
    await app.tap(find.text(enter));
    await app.waitFor(find.byType(EntryScreen));
    await app.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();

    // Another device has decided.
    app.server.reviewItems[id]!['status'] = 'resolved';
    app.server.change();
    await app.waitFor(find.text('Nothing to review'));
    await app.settle();
    expect(find.byType(UnrecognizedDone), findsNothing);
  });

  testApp('one that another device has decided is dismissed', (
    tester,
    app,
  ) async {
    final id = await open(app, device: _elsewhere);
    await app.tap(find.text('Dismiss'));
    await app.waitFor(find.byType(DismissScreen));
    app.server.reviewItems[id]!['status'] = 'dismissed';
    app.server.change();
    await submit(app);

    await app.waitFor(find.text('Nothing to review'));
    expect(find.byType(DismissScreen), findsNothing);
  });

  testApp('an expense is named before it is dismissed', (tester, app) async {
    await open(app, text: purchase);
    await app.tap(find.text('Dismiss'));
    await app.waitFor(
      find.text('The expense will not be recorded. This cannot be undone.'),
    );
    await tester.pumpAndSettle();

    expect(find.text(purchase), findsOneWidget);
    expect(find.text(nothing), findsNothing);
  });

  for (final (answer, status) in [
    ('entered', 'reviewed'),
    ('recognized', 'resolved'),
  ]) {
    testApp(
      'one that another device has $answer meanwhile does not say that it '
      'is dismissed',
      (tester, app) async {
        final id = await open(app, device: _elsewhere);
        await app.tap(find.text('Dismiss'));
        await app.waitFor(find.byType(DismissScreen));
        app.server.reviewItems[id]!['status'] = status;
        app.server.change();
        await submit(app);
        await app.waitFor(find.text('Nothing to review'));
        await app.settle();

        expect(find.text('Dismissed, nothing is recorded'), findsNothing);
      },
    );
  }

  testApp('a refused dismissal says so and can be repeated', (
    tester,
    app,
  ) async {
    await open(app, device: _elsewhere);
    app.server.commandRefusal = ('notFound', const {});
    await dismiss(app);
    await app.waitFor(find.byType(RefusalBlock));

    app.server.commandRefusal = null;
    await submit(app);
    await app.waitFor(find.text('Dismissed, nothing is recorded'));
  });

  for (final (code, texts) in [
    (
      'pairBroken',
      [
        'The link with this joint payer is broken',
        'The shared ledger can only be read.',
      ],
    ),
    ('sharesMismatch', ['The shares are not the whole amount']),
  ]) {
    testApp('$code of a joint payer is said in words', (tester, app) async {
      await open(app, device: _elsewhere);
      app.server.commandRefusal = (code, const {});
      await dismiss(app);
      await app.waitFor(find.byType(RefusalBlock));

      for (final text in texts) {
        expect(find.textContaining(text), findsOneWidget);
      }
    });
  }

  testApp('a dismissal whose answer was lost is one', (tester, app) async {
    await open(app, device: _elsewhere);
    app.server.losesAnswerTo = 'POST /v1/commands';
    await dismiss(app);
    await app.waitFor(find.byType(RefusalBlock));

    await submit(app);
    await app.waitFor(find.text('Dismissed, nothing is recorded'));
    expect(app.server.applied, hasLength(1));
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

    testApp('has its text above the form, and it stays here', (
      tester,
      app,
    ) async {
      await open(app, text: purchase);
      await app.tap(find.text(enter));
      await app.waitFor(find.byType(EntryScreen));
      await app.waitFor(app.field('Amount'));
      await tester.pumpAndSettle();
      expect(find.text(purchase), findsOneWidget);
      expect(find.text('The text is only on this device.'), findsOneWidget);

      await tester.enterText(app.field('Amount'), '23.60');
      await tester.pumpAndSettle();
      await app.submit();
      await app.waitFor(find.text('Entered by hand'));
      await app.waitUntil(() => app.server.applied.isNotEmpty);
      expect('${app.server.applied}', isNot(contains('Grocery')));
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
        ..addSource(
          'com.bank',
          deviceId: _elsewhere.id,
          accountId: cash,
          appLabel: 'My bank',
        )
        ..addUnrecognized(_ref, device: _elsewhere)
        ..change();
      await openReviewTab(app);
      await app.waitUntil(
        () => find.byType(UnrecognizedCard).evaluate().isNotEmpty,
      );
      // The first card has it already: the user can answer at once.
      expect(find.text('My bank, today 11:00'), findsOneWidget);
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

  group('a template that is saved from the card', () {
    /// The app is read for the card, without a template. The id of the account.
    Future<String> start(AppHarness app, {bool hasAccount = true}) async {
      app.parser = const PatientRunner();
      final (:card, cash: _, savings: _) = await openFeed(app);
      await keepText(app, purchase);
      app.server
        ..addSource(
          'com.bank',
          deviceId: app.session.deviceId.value,
          appLabel: 'My bank',
          accountId: hasAccount ? card : null,
          silenceDays: 9,
          warningHidden: true,
        )
        ..addUnrecognized(_ref)
        ..applied.clear()
        ..change();
      await openReviewTab(app);
      await app.tap(find.text(create));
      await app.waitFor(find.byType(TemplateScreen));
      await app.waitFor(find.text('-23.60'));

      return card;
    }

    List<Object?> sent(AppHarness app) => [
      for (final command in app.server.applied) command['type'],
    ];
    const all = [
      'saveTemplate',
      'saveNotificationSource',
      'recordNotification',
    ];

    testApp('reads the app from then on, and this text at once', (
      tester,
      app,
    ) async {
      final card = await start(app);
      expect(find.text('Save the template'), findsNothing);
      await app.tap(find.text(run));
      await app.waitFor(find.text('1 new transaction'));

      expect(sent(app), all);
      final id = app.server.templates.keys.single;
      expect(payloadOf(app, 'saveNotificationSource'), {
        'package': 'com.bank',
        'appLabel': 'My bank',
        'templateId': id,
        'accountId': card,
        'silenceDays': 9,
        'warningHidden': true,
      });
      await app.tap(find.text('Go to review'));
      await app.waitFor(find.text('Nothing to review'));
      await tester.pumpAndSettle();
      expect(find.byType(RerunScreen), findsNothing);
      expect(find.byType(TemplateScreen), findsNothing);
    });

    for (final (step, name) in [
      (1, 'the template'),
      (2, 'the app'),
      (3, 'the transaction'),
    ]) {
      testApp('is there once when the answer about $name was lost', (
        tester,
        app,
      ) async {
        await start(app);
        var commands = 0;
        app.server.onCommand = (_) {
          if (++commands == step) {
            app.server.losesAnswerTo = 'POST /v1/commands';
          }
        };
        await app.tap(find.text(run));

        if (step < 3) {
          await app.waitFor(find.byType(RefusalBlock));
          await submit(app);
        }

        await app.waitFor(find.textContaining('new transaction'));
        await app.waitUntil(() => sent(app).contains('recordNotification'));
        await app.settle();
        expect(app.server.templates, hasLength(1));
        expect(
          sent(app).where((type) => type == 'recordNotification'),
          hasLength(1),
        );
        expect(app.server.notificationSources.single['template_id'], isNotNull);
      });
    }

    testApp('does not bring back an app that was given up meanwhile', (
      tester,
      app,
    ) async {
      await start(app);
      app.server.removeSource('com.bank', app.session.deviceId.value);
      await app.settle();
      await app.tap(find.text(run));
      await app.waitFor(
        find.text('This device does not read this app any more'),
      );

      expect(sent(app), ['saveTemplate']);
      expect(app.server.notificationSources, isEmpty);
    });

    testApp('is the same one after the way back from the result', (
      tester,
      app,
    ) async {
      await start(app);
      await app.tap(find.text(run));
      await app.waitFor(find.text('1 new transaction'));
      await app.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      await typeIn(app, 'Skip if the text has', 'advert');
      await submit(app);
      await app.waitFor(find.text('No new transactions'));

      expect(app.server.templates, hasLength(1));
      expect(sent(app), [...all, 'saveTemplate']);
    });

    testApp('is there once when the app was refused', (tester, app) async {
      await start(app);
      var commands = 0;
      app.server.onCommand = (_) => app.server.commandRefusal = ++commands == 2
          ? ('notFound', const {})
          : null;
      await app.tap(find.text(run));
      await app.waitFor(find.byType(RefusalBlock));
      await typeIn(app, 'Skip if the text has', 'advert');
      await submit(app);
      await app.waitFor(find.text('1 new transaction'));

      expect(app.server.templates, hasLength(1));
    });

    testApp('without an account asks for it', (tester, app) async {
      await start(app, hasAccount: false);
      await app.tap(find.text(run));
      await app.waitFor(find.text('This app has no account'));

      expect(find.text('Choose the account'), findsOneWidget);
      await app.tap(find.text('Back to the template'));
      await tester.pumpAndSettle();
      await app.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      // Not another one of the same app.
      expect(find.text(create), findsNothing);
      expect(find.text('Correct the template'), findsOneWidget);
    });
  });

  testApp('the account of an app is chosen on the card, and its notifications '
      'are read', (tester, app) async {
    app.parser = const PatientRunner();
    await openFeed(app);
    await keepText(app, purchase);
    final template = app.server.addTemplate(templateOf(purchase));
    app.server
      ..addAccount('Wallet')
      ..addSource(
        'com.bank',
        deviceId: app.session.deviceId.value,
        appLabel: 'My bank',
        templateId: template,
      )
      ..addUnrecognized(_ref, reason: 'unbound')
      ..change();
    await openReviewTab(app);
    await app.waitFor(find.text('Not bound to an account'));

    await app.tap(find.text('Choose the account'));
    await app.tap(find.text('Choose'));
    await app.tap(find.text('Wallet'));
    await tester.pumpAndSettle();
    await app.submit();
    await app.waitFor(find.text('1 new transaction'));

    await app.submit();
    await app.waitFor(find.text('Nothing to review'));
    expect(find.text('Choose the account'), findsNothing);
  });

  testApp('a template of the app that nobody uses here is taken', (
    tester,
    app,
  ) async {
    await openFeed(app);
    await keepText(app, purchase);
    final id = app.server.addTemplate(templateOf(purchase));
    app.server
      ..addSource('com.bank', deviceId: app.session.deviceId.value)
      ..addUnrecognized(_ref)
      ..change();
    await openReviewTab(app);
    await app.tap(find.text('Correct the template'));
    await app.waitFor(find.byType(TemplateScreen));

    expect(tester.widget<TemplateScreen>(find.byType(TemplateScreen)).id, id);
  });

  testApp('a template that another phone reads the app with is not changed', (
    tester,
    app,
  ) async {
    await openFeed(app);
    await keepText(app, purchase);
    final id = app.server.addTemplate(templateOf(purchase));
    app.server
      ..addSource('com.bank', deviceId: app.session.deviceId.value)
      ..addSource('com.bank', deviceId: _elsewhere.id, templateId: id)
      ..addUnrecognized(_ref)
      ..change();
    await openReviewTab(app);
    await app.waitFor(find.byType(UnrecognizedCard));
    await app.settle();
    expect(find.text('Correct the template'), findsNothing);

    await app.tap(find.text(create));
    await app.waitFor(find.byType(TemplateScreen));
    expect(
      tester.widget<TemplateScreen>(find.byType(TemplateScreen)).id,
      isNull,
    );
  });

  for (final (language, brightness) in [
    ('en', Brightness.light),
    ('ru', Brightness.dark),
    ('uk', Brightness.dark),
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
          labeledTapTargetGuideline,
          iOSTapTargetGuideline,
        ]) {
          await expectLater(tester, meetsGuideline(guideline), reason: state);
        }

        // It counts every pixel in the place of a text, also those of the bar
        // that covers a part of it. Here nothing is covered.
        tester.view.physicalSize = const Size(320, 2400);
        await tester.pumpAndSettle();
        await expectContrast(tester, language, reason: state);
        tester.view.physicalSize = const Size(320, 640);
        await tester.pumpAndSettle();
      }

      await check('the card');
      final dismiss = lookupAppLocalizations(Locale(language))
          .unrecognizedDismiss;
      await tester.ensureVisible(find.text(dismiss));
      await tester.pumpAndSettle();
      await check('its buttons');
      await app.tap(find.text(dismiss));
      await app.waitFor(find.byType(DismissScreen));
      await tester.pumpAndSettle();
      await check('the question');
      await submit(app);
      await app.waitFor(find.byType(UnrecognizedDone));
      await tester.pumpAndSettle();
      await check('dismissed');
    });
  }
}
