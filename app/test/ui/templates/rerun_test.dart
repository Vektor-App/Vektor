import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vektor_app/src/local/original_notification.dart';
import 'package:vektor_app/src/parse/isolate_parse_runner.dart';
import 'package:vektor_app/src/parse/parse_runner.dart';
import 'package:vektor_app/src/ui/review/review_section.dart';
import 'package:vektor_app/src/ui/templates/rerun_screen.dart';
import 'package:vektor_app/src/ui/templates/sample_screen.dart';
import 'package:vektor_app/src/ui/templates/template_screen.dart';
import 'package:vektor_app/src/ui/templates/templates_screen.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../support/app_harness.dart';
import '../../support/broken_words.dart';
import 'templates_support.dart';

const _spices = 'Shopping 45.00 EUR at SPICE HOUSE';

/// The clock of a widget test does not wait for the isolate.
class _PatientRunner implements ParseRunner {
  const _PatientRunner();

  @override
  Future<T> run<T>(ParseTask<T> task, Duration timeout) =>
      const IsolateParseRunner().run(task, const Duration(hours: 1));
}

String _ref(int number) =>
    '00000000-0000-4000-a009-${'$number'.padLeft(12, '0')}';

void main() {
  Future<void> open(
    AppHarness app, {
    Locale locale = const Locale('en'),
    Size size = const Size(390, 844),
    double textScale = 1,
    Brightness brightness = Brightness.light,
  }) {
    app.parser = const _PatientRunner();

    return openTemplates(
      app,
      locale: locale,
      size: size,
      textScale: textScale,
      brightness: brightness,
    );
  }

  const again = 'Save and run again on saved notifications';

  /// This device has caught the [texts], the last one first, an hour apart. The
  /// number of a text is that in its [_ref].
  Future<void> save(
    AppHarness app,
    List<String> texts, {
    String package = 'com.bank',
    int from = 0,
    Duration ago = Duration.zero,
  }) async {
    final db = app.session.db;

    await app.tester.runAsync(() async {
      for (final (index, text) in texts.indexed) {
        await db.saveOriginal(
          OriginalNotification(
            sourceRef: _ref(from + index),
            package: package,
            key: '$package $index',
            text: text,
            postedAt: app.clock.now().subtract(ago + Duration(hours: index)),
            isRecognized: false,
          ),
          UpdateSettings(app.session.data.newCommandId()),
        );
      }
      await db.delete(db.outbox).go();
    });
  }

  /// Read for the card, with a template made of [purchase]. Its id.
  String addBank(AppHarness app, {bool hasAccount = true}) {
    final id = app.server.addTemplate(templateOf(purchase));
    final card = app.server.addAccount('Card');
    app.server.addSource(
      'com.bank',
      deviceId: app.session.deviceId.value,
      appLabel: 'My bank',
      templateId: id,
      accountId: hasAccount ? card : null,
    );
    app.server.change();

    return id;
  }

  Future<void> openBank(AppHarness app) async {
    await app.waitFor(find.text('My bank'));
    await app.tap(find.text('My bank'));
    await app.waitFor(find.byType(TemplateScreen));
    await app.settle();
  }

  /// With one saved notification.
  Future<void> openTemplate(AppHarness app) async {
    await open(app);
    addBank(app);
    await save(app, [purchase]);
    await openBank(app);
  }

  Future<void> runAgain(AppHarness app) async {
    await app.tester.pumpAndSettle();
    await app.tap(find.text(again));
    await app.waitFor(find.byType(RerunScreen));
  }

  /// The value of the line [label].
  Finder line(String label, int value) => find.descendant(
    of: find.ancestor(of: find.text(label), matching: find.byType(Wrap)),
    matching: find.text('$value'),
  );

  group('S-18d a re-run', () {
    testApp('records what the template reads now, and says what it did', (
      tester,
      app,
    ) async {
      await open(app);
      addBank(app);
      await save(app, [purchase, _spices, 'Hello', 'Bye', 'Good evening']);
      app.server
        ..addTransaction(
          app.server.accounts.keys.first,
          -2360,
          columns: {'source_ref': _ref(0)},
        )
        ..addUnrecognized(_ref(1))
        ..addUnrecognized(_ref(2))
        ..addUnrecognized(_ref(3), status: 'dismissed')
        ..change();
      await openBank(app);
      await app.tap(find.text('Text'));
      await typeIn(
        app,
        'Text of the template',
        jsonEncode({
          ...templateOf(purchase),
          'knownWords': ['shopping'],
          'expenseIf': 'purchase|shopping',
        }),
      );
      await runAgain(app);
      await app.waitFor(find.text('1 new transaction'));

      expect(line('Left the review queue', 1), findsOneWidget);
      expect(line('Recorded before, not changed', 1), findsOneWidget);
      expect(line('Dismissed before, not changed', 1), findsOneWidget);
      expect(line('Still unrecognized', 2), findsOneWidget);
      expect(find.text('Sent when there is a connection'), findsNothing);
      final [saved, recorded] = app.server.applied;
      expect(saved['type'], 'saveTemplate');
      expect(recorded['type'], 'recordNotification');
      final payload = recorded['payload']! as Map;
      expect(payload['sourceRef'], _ref(1));
      expect('$recorded', isNot(contains('Shopping')));

      // Nothing is left to do with the template.
      await app.tap(find.text('Done'));
      await app.waitFor(find.byType(TemplatesScreen));
      await tester.pumpAndSettle();
      expect(find.byType(TemplateScreen), findsNothing);
    });

    testApp('leads to the review', (tester, app) async {
      await open(app);
      addBank(app);
      await save(app, ['Hello']);
      await openBank(app);
      await runAgain(app);
      await app.waitFor(find.text('No new transactions'));

      await app.tap(find.text('Go to review'));
      await app.waitFor(find.byType(ReviewSection));
      await tester.pumpAndSettle();
      expect(find.byType(RerunScreen), findsNothing);
      expect(find.byType(TemplateScreen), findsNothing);
    });

    testApp('with nothing to review is just done', (tester, app) async {
      await open(app);
      addBank(app);
      await save(app, [purchase]);
      app.server
        ..addTransaction(
          app.server.accounts.keys.first,
          -2360,
          columns: {'source_ref': _ref(0)},
        )
        ..change();
      await openBank(app);
      await runAgain(app);
      await app.waitFor(find.text('No new transactions'));

      expect(line('Recorded before, not changed', 1), findsOneWidget);
      expect(find.text('Go to review'), findsNothing);
      expect(find.text('Done'), findsOneWidget);
    });

    testApp('the template is saved, so leaving it asks nothing', (
      tester,
      app,
    ) async {
      await open(app);
      addBank(app);
      await save(app, [purchase]);
      await openBank(app);
      await typeIn(app, 'Skip if the text has', 'advert');
      await runAgain(app);
      await app.waitFor(find.text('1 new transaction'));
      await app.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      expect(find.byType(TemplateScreen), findsOneWidget);

      await app.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      expect(find.byType(TemplatesScreen), findsOneWidget);
      expect(find.byType(TemplateScreen), findsNothing);
      expect(
        ((payloadOf(app, 'saveTemplate')['template']! as Map)['skipIf']),
        contains('advert'),
      );
    });

    testApp('is not there while the template is wrong, nor for a new one', (
      tester,
      app,
    ) async {
      await open(app);
      addBank(app);
      await openBank(app);
      await app.waitFor(find.text(again));
      await app.tap(find.text('Text'));
      await typeIn(app, 'Text of the template', '{');
      await tester.pumpAndSettle();
      expect(find.text(again), findsNothing);
    });
  });

  testApp('a re-run that loses the connection says what waits', (
    tester,
    app,
  ) async {
    await openTemplate(app);
    // The template is saved, the transaction does not get there.
    var commands = 0;
    app.server.onCommand = (_) {
      if (++commands < 2) return;

      app.server
        ..isOnline = false
        ..wake();
    };
    await runAgain(app);
    await app.waitFor(find.text('1 new transaction'));

    expect(line('Sent when there is a connection', 1), findsOneWidget);
    expect(app.server.applied.single['type'], 'saveTemplate');
  });

  testApp('a re-run that has failed goes on and records nothing twice', (
    tester,
    app,
  ) async {
    await openTemplate(app);
    final db = app.session.db;
    await app.act(
      () => db.customStatement(
        'CREATE TRIGGER refuse BEFORE UPDATE ON original_notifications '
        "BEGIN SELECT RAISE(ABORT, 'refused'); END",
      ),
    );
    await runAgain(app);
    await app.waitFor(find.text('Try again'));

    await app.act(() => db.customStatement('DROP TRIGGER refuse'));
    await app.waitUntil(() => app.server.applied.length == 2);
    await app.settle();
    await app.tap(find.text('Try again'));
    await app.waitFor(find.text('No new transactions'));
    expect(line('Recorded before, not changed', 1), findsOneWidget);
    expect(app.server.applied, hasLength(2));
  });

  testApp('a lost answer of the template is asked for before the re-run', (
    tester,
    app,
  ) async {
    await openTemplate(app);
    app.server.losesAnswerTo = 'POST /v1/commands';
    await tester.pumpAndSettle();
    await app.tap(find.text(again));
    await app.waitFor(find.text('Server unavailable'));
    expect(find.byType(RerunScreen), findsNothing);

    await app.tap(find.text(again));
    await app.waitFor(find.text('1 new transaction'));
    expect(
      [for (final command in app.server.applied) command['type']],
      ['saveTemplate', 'recordNotification'],
    );
  });

  testApp('S-18e a re-run on a device without saved notifications', (
    tester,
    app,
  ) async {
    await open(app);
    addBank(app);
    // Of another app, and too old.
    await save(app, [purchase], package: 'com.other');
    await save(app, [purchase], from: 1, ago: const Duration(days: 91));
    await openBank(app);
    await runAgain(app);

    await app.waitFor(
      find.text('There are no saved notifications on this device'),
    );
    expect(
      find.text('Run the template again on the phone that caught them.'),
      findsOneWidget,
    );
    expect(app.server.applied.single['type'], 'saveTemplate');
    await app.tap(find.text('Back to the template'));
    await tester.pumpAndSettle();
    expect(find.byType(TemplateScreen), findsOneWidget);
  });

  testApp('a re-run of an app without an account says so', (tester, app) async {
    await open(app);
    addBank(app, hasAccount: false);
    await save(app, [purchase]);
    await openBank(app);
    await runAgain(app);

    await app.waitFor(find.text('This app has no account'));
    expect(app.server.applied.single['type'], 'saveTemplate');
  });

  testApp('a re-run of an app that is not read any more says so', (
    tester,
    app,
  ) async {
    app.server.addTemplate(templateOf(purchase));
    app.server.addAccount('Card');
    await open(app);
    await save(app, [purchase]);
    await app.tap(find.text('com.bank'));
    await app.settle();
    await runAgain(app);

    await app.waitFor(find.text('This device does not read this app any more'));
    expect(app.server.applied.single['type'], 'saveTemplate');
  });

  group('a saved notification', () {
    testApp('gives a new template with its app', (tester, app) async {
      await open(app);
      addBank(app);
      await save(app, [purchase, _spices, purchase]);
      await save(app, ['Bizum'], package: 'com.other', from: 9);
      await app.waitFor(find.text('My bank'));
      await app.tap(find.text('New template'));
      await app.waitFor(find.text('Choose a notification'));

      expect(find.text('The last 90 days.'), findsOneWidget);
      expect(find.text(purchase), findsOneWidget);
      expect(find.text('My bank, today 13:00'), findsOneWidget);
      expect(find.text('com.other, today 13:00'), findsOneWidget);
      expect(app.field('Or paste a text'), findsOneWidget);

      await app.tap(find.text(purchase));
      await app.waitFor(find.byType(TemplateScreen));
      await app.waitFor(find.text('-23.60'));
      await submit(app);
      await app.waitFor(find.text('The template is saved'));
      expect((payloadOf(app)['template']! as Map)['package'], 'com.bank');
    });

    testApp('is another sample, only of the same app', (tester, app) async {
      await open(app);
      addBank(app);
      await save(app, [purchase, _spices]);
      await save(app, ['Bizum'], package: 'com.other', from: 9);
      await openBank(app);
      await app.tap(find.text('Paste a notification'));
      await app.waitFor(find.text('Saved on this device'));
      expect(find.text('Bizum'), findsNothing);
      expect(find.text('today 13:00'), findsOneWidget);

      await app.tap(find.text(purchase));
      await app.waitFor(find.text('-23.60'));
      expect(find.byType(SampleScreen), findsNothing);
      // It is there already.
      await app.tap(find.text('Another sample'));
      await app.waitFor(find.text(_spices));
      expect(find.text(purchase), findsNothing);
    });

    testApp('of many: the last ones, and more on demand', (tester, app) async {
      await open(app);
      await save(app, [for (var i = 0; i < 30; i++) 'Text number $i']);
      await app.tap(find.text('New template'));
      await app.waitFor(find.text('Saved on this device'));
      expect(find.textContaining('Text number'), findsNWidgets(5));

      await app.tap(find.text('Show more'));
      expect(find.textContaining('Text number'), findsNWidgets(25));
      await app.tap(find.text('Show more'));
      expect(find.textContaining('Text number'), findsNWidgets(30));
      expect(find.text('Show more'), findsNothing);
    });

    testApp('is not offered when it is older than 90 days', (
      tester,
      app,
    ) async {
      await open(app);
      await save(app, [purchase], ago: const Duration(days: 91));
      await app.tap(find.text('New template'));
      await app.waitFor(find.text('Paste a notification'));
      await app.settle();

      expect(find.text('Saved on this device'), findsNothing);
    });
  });

  for (final (language, brightness) in [
    ('en', Brightness.light),
    ('ru', Brightness.dark),
  ]) {
    testApp('the screens fit a small phone with large letters: $language', (
      tester,
      app,
    ) async {
      final isRu = language == 'ru';
      Future<void> check(String screen) async {
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: screen);
        expect(brokenWords(tester), isEmpty, reason: screen);
        for (final guideline in [
          textContrastGuideline,
          labeledTapTargetGuideline,
          iOSTapTargetGuideline,
        ]) {
          await expectLater(tester, meetsGuideline(guideline), reason: screen);
        }
      }

      await loadNunito(tester);
      await openTemplates(
        app,
        locale: Locale(language),
        size: const Size(320, 640),
        textScale: 2,
        brightness: brightness,
      );
      addBank(app);
      await save(app, [purchase, _spices, 'Hello']);
      await app.waitFor(find.text('My bank'));
      await app.tap(find.text(isRu ? 'Новый шаблон' : 'New template'));
      await app.waitFor(
        find.text(
          isRu ? 'Сохранённые на этом устройстве' : 'Saved on this device',
        ),
      );
      await check('the saved ones');
      await app.tap(find.byTooltip(isRu ? 'Назад' : 'Back'));
      await tester.pumpAndSettle();

      await openBank(app);
      await app.tap(
        find.text(
          isRu ? 'Сохранить и повторить на сохранённых уведомлениях' : again,
        ),
      );
      await app.waitFor(
        find.text(isRu ? '1 новая операция' : '1 new transaction'),
      );
      await check('the report');
    });
  }
}
