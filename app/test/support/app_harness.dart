import 'dart:async';

import 'package:flutter/foundation.dart' show precisionErrorTolerance;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vektor_app/l10n/app_localizations.dart';
import 'package:vektor_app/main.dart';
import 'package:vektor_app/src/app_icon/app_icon.dart';
import 'package:vektor_app/src/local/auth.dart';
import 'package:vektor_app/src/local/server_url.dart';
import 'package:vektor_app/src/local/theme_setting.dart';
import 'package:vektor_app/src/local/time_zone.dart';
import 'package:vektor_app/src/parse/isolate_parse_runner.dart';
import 'package:vektor_app/src/parse/parse_runner.dart';
import 'package:vektor_app/src/ui/app_scope.dart';
import 'package:vektor_app/src/ui/auth/auth_view.dart';
import 'package:vektor_app/testing.dart';
import 'package:vektor_core/testing.dart';

import 'fake_server.dart';
import 'field_gaps.dart';
import 'test_storage.dart';
import 'wide.dart';

const password = 'correct horse';
final serverUrl = ServerUrl.parse('https://vektor.example.org');

/// A widget test of the whole app on a [FakeServer].
void testApp(
  String description,
  Future<void> Function(WidgetTester tester, AppHarness app) body,
) => testWidgets(description, (tester) async {
  final app = AppHarness._(tester);

  try {
    await body(tester, app);
  } finally {
    await tester.pumpWidget(const SizedBox());
    var isClosed = false;
    unawaited(app._close().whenComplete(() => isClosed = true));
    await app.waitUntil(() => isClosed);
  }
});

final _loading = find.byWidgetPredicate(
  (widget) =>
      widget is Text &&
      AppLocalizations.supportedLocales.any(
        (locale) =>
            widget.data == lookupAppLocalizations(locale).devicesLoading,
      ),
);

class AppHarness {
  AppHarness._(this.tester);

  final WidgetTester tester;
  final storage = TestStorage();
  final server = FakeServer()
    ..users['alex'] = (password: password, isTemporary: false);
  final files = FakeFileAccess();
  ParseRunner parser = const IsolateParseRunner();

  /// Null: a device that reads no notifications.
  FakeNotificationChannel? notifications;

  /// Null: a device whose icon cannot change.
  AppIcon? appIcon;
  final clock = FakeClock(DateTime.utc(2026, 12, 24, 12));
  late Auth auth = _start();

  /// The app is started again, with the same data.
  void restart() => auth = _start();

  Auth _start() =>
      Auth(server.client, clock, SeededRandomSource(1), files.deleteCopies);

  Future<void> show({
    Locale locale = const Locale('en'),
    Size size = const Size(390, 844),
    double textScale = 1,
    Brightness brightness = Brightness.light,
    String? deviceTimeZone = 'Europe/Berlin',
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    tester.platformDispatcher
      ..localesTestValue = [locale]
      ..textScaleFactorTestValue = textScale
      ..platformBrightnessTestValue = brightness;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);

    loadTimeZones();
    await tester.runAsync(auth.open);
    final theme = (await tester.runAsync(ThemeSetting.read))!;
    await tester.pumpWidget(
      AppScope(
        auth: auth,
        lifecycle: AppLifecycleListener(),
        deviceTimeZone: deviceTimeZone,
        theme: theme,
        parser: parser,
        files: files,
        notifications: notifications,
        appIcon: appIcon,
        child: AuthView(
          app: (key, locale, home) => VektorApp(
            key: key,
            locale: locale,
            themeMode: theme.value.mode,
            palette: theme.value.palette,
            home: home,
          ),
        ),
      ),
    );
    await tester.pump();
  }

  /// Signs in without the screen, and waits for the first sync.
  Future<void> signIn({String withPassword = password}) async {
    await tester.runAsync(
      () => auth.signIn(
        serverUrl: serverUrl,
        login: 'alex',
        password: withPassword,
        deviceName: 'Phone',
      ),
    );
    await tester.pump();
    await waitUntil(
      () => find.byType(CircularProgressIndicator).evaluate().isEmpty,
      reason: 'the first sync',
    );
  }

  Session get session => (auth.state as SignedIn).session;

  /// The connection is lost, and the app knows it.
  Future<void> goOffline() async {
    server
      ..isOnline = false
      ..wake();
    await tester.runAsync(
      () => session.engine.status.firstWhere((status) => !status.online),
    );
    server.requests.clear();
  }

  Future<void> goOnline() async {
    server.isOnline = true;
    await tester.runAsync(
      () => session.engine.status.firstWhere((status) => status.online),
    );
  }

  Finder field(String label) => find.descendant(
    of: find.ancestor(
      of: find.text(label),
      matching: find.byType(MergeSemantics),
    ),
    matching: find.byType(TextField),
  );

  /// The user can type in it at once.
  bool isTypingIn(String label) =>
      tester.testTextInput.isVisible &&
      tester
          .widget<EditableText>(
            find.descendant(
              of: field(label),
              matching: find.byType(EditableText),
            ),
          )
          .focusNode
          .hasPrimaryFocus;

  /// Lets the database work, which is in an isolate of its own. Not for a finder
  /// with `first`, `last` or `at`: it throws while there is nothing to find.
  ///
  /// A screen is there before its data: it is waited for as well.
  Future<void> waitFor(Finder finder) async {
    await waitUntil(
      () => finder.evaluate().isNotEmpty && _loading.evaluate().isEmpty,
      reason: '$finder, and nothing that still loads',
    );
    // The end of the transition between screens.
    await tester.pump(const Duration(seconds: 1));
    // A Russian or Ukrainian date can end with a full stop of its own.
    expect(find.textContaining('..', findRichText: true), findsNothing);

    // With less a label reads as a part of the field above it.
    for (final (:label, :gap) in fieldGaps(tester)) {
      expect(
        gap,
        greaterThanOrEqualTo(12 - precisionErrorTolerance),
        reason: 'above "$label"',
      );
    }

    if (tester.view.physicalSize.width >= 800) {
      expect(wideProblems(tester), isEmpty);
    }
  }

  Future<void> waitUntil(
    bool Function() isTrue, {
    String? reason,
    Duration step = const Duration(milliseconds: 50),
  }) async {
    final waited = Stopwatch()..start();

    while (!isTrue()) {
      if (waited.elapsed > const Duration(seconds: 10)) {
        fail('Waited too long: $reason');
      }
      await tester.runAsync(() => pumpEventQueue(times: 5));
      await tester.pump(step);
    }
  }

  /// Everything that can still happen by itself has happened.
  Future<void> settle() async {
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(pumpEventQueue);
      await tester.pump();
    }
  }

  /// What the user does. Its work runs in real time: the database is not in the
  /// fake one of the test.
  Future<void> act(Future<void> Function() act) async {
    await tester.runAsync(() async {
      await act();
      await pumpEventQueue();
    });
    // The builder of the result listens only from the next frame on.
    await tester.pump();
    await tester.runAsync(pumpEventQueue);
    await tester.pump();
  }

  /// Waits for it like the user: a screen can still read the database.
  Future<void> tap(Finder finder) async {
    await waitUntil(() => finder.evaluate().isNotEmpty, reason: '$finder');
    await tester.ensureVisible(finder);
    await tester.pump();
    await act(() => tester.tap(finder));
  }

  Future<void> submit() => tap(find.byType(FilledButton));

  bool get canSubmit =>
      tester.widget<FilledButton>(find.byType(FilledButton)).enabled;

  Future<void> _close() async {
    if (auth.state
        case SignedIn(:final session) || PasswordChangeNeeded(:final session)) {
      await session.engine.stop();
      await session.db.close();
    }
    storage.delete();
  }
}

/// A text of the app with any value in it.
RegExp around(String Function(String value) text) =>
    RegExp(RegExp.escape(text('#')).replaceFirst('#', '.*'));
