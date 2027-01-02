import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vektor_app/src/local/auth.dart';
import 'package:vektor_app/src/ui/app_card.dart';
import 'package:vektor_app/src/ui/auth/devices_screen.dart';
import 'package:vektor_app/src/ui/auth/end_device_screen.dart';
import 'package:vektor_app/src/ui/feed/payout_road.dart';
import 'package:vektor_app/src/ui/data/data_screen.dart';
import 'package:vektor_app/src/ui/main_screen.dart';
import 'package:vektor_app/src/ui/more/sign_out_screen.dart';
import 'package:vektor_app/src/ui/theme.dart';
import 'package:vektor_core/vektor_core.dart';

import '../support/app_harness.dart';
import '../support/broken_words.dart';
import '../support/contrast.dart';
import '../support/fake_server.dart';
import '../support/forecast.dart';

const _command = 'POST /v1/commands';
const _laptop = '3f2504e0-4f89-41d3-9a0c-0305e82c3301';

String _session(int number) => '00000000-0000-4000-8000-00000000000$number';

void main() {
  /// Signed in on this device and twice on a laptop, in "More".
  Future<void> openMore(AppHarness app) async {
    await app.show();
    app.server.rows = [
      sessionRow(
        _session(1),
        deviceId: _laptop,
        name: 'Old name',
        lastSeenAt: DateTime(2026, 3, 1, 9).toUtc().toIso8601String(),
      ),
      sessionRow(
        _session(2),
        deviceId: _laptop,
        name: 'Laptop, web',
        lastSeenAt: DateTime(2026, 3, 2, 21, 40).toUtc().toIso8601String(),
      ),
      sessionRow(
        _session(3),
        deviceId: annaDevice,
        name: 'Tablet',
        lastSeenAt: DateTime(2025, 11, 5, 8, 5).toUtc().toIso8601String(),
      ),
      sessionRow(
        _session(4),
        deviceId: app.storage.deviceId,
        name: 'Android phone',
        // The server writes it at most once in a while.
        lastSeenAt: DateTime(2025, 10, 1).toUtc().toIso8601String(),
      ),
    ];
    await app.signIn();
    await app.tap(find.text('More'));
    await app.waitFor(find.text('3 devices'));
  }

  Future<void> openLaptop(AppHarness app) async {
    await openMore(app);
    await app.tap(find.text('Devices'));
    await app.waitFor(find.text('Laptop, web'));
    await app.tap(find.text('End').first);
    await app.waitFor(find.byType(EndDeviceScreen));
  }

  testApp('every section opens, on a phone and in a wide window', (
    tester,
    app,
  ) async {
    app.server.addAccount('Cash');
    await app.show();
    await app.signIn();
    await app.waitFor(find.text('You can spend'));

    for (final size in const [Size(390, 844), Size(1440, 900)]) {
      tester.view.physicalSize = size;
      await tester.pump();
      final isWide = size.width > 1000;
      expect(find.byType(SideBar), isWide ? findsOneWidget : findsNothing);
      expect(find.byType(BottomBar), isWide ? findsNothing : findsOneWidget);

      if (isWide) {
        expect(tester.getTopLeft(find.text('Vektor')).dy, lessThan(60));
      }

      for (final name in ['Review', 'Plan', 'Savings', 'More', 'Feed']) {
        await tester.tap(find.text(name).last);
        await tester.pump();
        if (name == 'Feed') {
          await app.waitFor(find.text('You can spend'));
          continue;
        }

        // The title and the tab.
        expect(find.text(name), findsNWidgets(2));

        if (name == 'Review') {
          await app.waitFor(find.text('Nothing to review'));
        } else if (name == 'Plan') {
          await app.waitFor(find.text('Mandatory payments'));
        } else if (name == 'Savings') {
          await app.waitFor(find.text('Create a savings account'));
        }
      }
    }
  });

  testApp('the highlight of a tab is round and inside the bar', (
    tester,
    app,
  ) async {
    await app.show();
    await app.signIn();

    for (final (size, bar) in [
      (const Size(390, 844), BottomBar),
      (const Size(1440, 900), SideBar),
    ]) {
      tester.view.physicalSize = size;
      await tester.pumpAndSettle();
      final tabs = find.descendant(
        of: find.byType(bar),
        matching: find.byType(InkWell),
      );
      expect(tabs, findsNWidgets(5));

      for (final tab in tester.widgetList<InkWell>(tabs)) {
        expect(
          tab.customBorder,
          isA<RoundedRectangleBorder>().having(
            (shape) => shape.borderRadius,
            'radius',
            const BorderRadius.all(AppRadius.chip),
          ),
        );
      }

      final area = tester.getRect(find.byType(bar));
      expect(tester.getRect(tabs.first).left, greaterThanOrEqualTo(8));
      expect(
        tester.getRect(tabs.last).right,
        lessThanOrEqualTo(area.right - 8),
      );
    }
  });

  testApp('the names of the tabs do not touch in a large font', (
    tester,
    app,
  ) async {
    await app.show(
      locale: const Locale('ru'),
      size: const Size(320, 640),
      textScale: 2,
    );
    await app.signIn();

    final names = [
      for (final name in ['Лента', 'Разбор', 'План', 'Копилки', 'Ещё'])
        tester.getRect(
          find.descendant(
            of: find.byType(BottomBar),
            matching: find.text(name),
          ),
        ),
    ];
    for (final (index, name) in names.skip(1).indexed) {
      expect(name.left - names[index].right, greaterThan(5));
    }
  });

  Future<void> openData(AppHarness app) async {
    await openMore(app);
    expect(find.text('Save to a file, sign out, delete'), findsOneWidget);
    await app.tap(find.text('Data and account'));
    await app.waitFor(find.byType(DataScreen));
  }

  testApp('a line of "More" has room around its text', (tester, app) async {
    await openMore(app);

    for (final title in ['Accounts', 'Settings', 'Data and account']) {
      final line = tester.getRect(
        find.ancestor(of: find.text(title), matching: find.byType(InkWell)),
      );
      final card = tester.getRect(
        find.ancestor(of: find.text(title), matching: find.byType(AppCard)),
      );
      final text = tester.getRect(find.text(title));
      expect(text.left - line.left, 12, reason: title);
      expect(text.left - card.left, 16, reason: title);
    }
  });

  testApp('devices: one row for a device, this one first', (tester, app) async {
    await openMore(app);
    await app.tap(find.text('Devices'));
    await app.waitFor(find.text('Laptop, web'));

    final names = ['Android phone', 'Laptop, web', 'Tablet'];
    final tops = [for (final name in names) tester.getTopLeft(find.text(name))];
    expect(tops[0].dy, lessThan(tops[1].dy));
    expect(tops[1].dy, lessThan(tops[2].dy));
    expect(find.text('Old name'), findsNothing);
    expect(find.text('now'), findsOneWidget);
    expect(find.text('this device'), findsOneWidget);
    // Another device tells its day, not its time.
    expect(find.text('Mar 2'), findsOneWidget);
    expect(find.text('Nov 5, 2025'), findsOneWidget);
    // Not for this device.
    expect(find.text('End'), findsNWidgets(2));
  });

  testApp('ending a device ends each of its sessions once', (
    tester,
    app,
  ) async {
    await openLaptop(app);
    expect(
      find.text(
        'This device will have to sign in again. '
        'Its unsent records will be deleted.',
      ),
      findsOneWidget,
    );
    final answer = Completer<void>();
    app.server.before = (request) async {
      if (request == _command) await answer.future;
    };

    await tester.runAsync(() async {
      await tester.tap(find.byType(FilledButton));
      await tester.tap(find.byType(FilledButton));
    });
    await tester.pump();
    expect(find.text('Ending the session'), findsOneWidget);
    answer.complete();
    await app.waitFor(find.byType(DevicesScreen));

    expect(app.server.terminated, [_session(1), _session(2)]);
  });

  testApp('"Keep" is disabled when the session may have ended already', (
    tester,
    app,
  ) async {
    await openLaptop(app);
    bool canKeep() => tester
        .widget<TextButton>(find.widgetWithText(TextButton, 'Keep'))
        .enabled;
    expect(canKeep(), isTrue);
    final answer = Completer<void>();
    app.server
      ..losesAnswerTo = _command
      ..before = (request) async {
        if (request == _command) await answer.future;
      };

    await app.submit();
    expect(find.text('Ending the session'), findsOneWidget);
    expect(canKeep(), isFalse);

    answer.complete();
    await app.waitFor(find.text('Server unavailable'));
    expect(canKeep(), isFalse);
    await app.submit();
    await app.waitFor(find.byType(DevicesScreen));
  });

  testApp('a device that ends while its screen closes leaves the list open', (
    tester,
    app,
  ) async {
    await openLaptop(app);
    final answer = Completer<void>();
    app.server.before = (request) async {
      if (request == _command) await answer.future;
    };

    await app.submit();
    await tester.tap(find.byTooltip('Back'));
    await tester.pump();
    answer.complete();
    // Within the transition: the screen is still there.
    await app.waitUntil(
      () => app.server.terminated.length == 2,
      step: Duration.zero,
    );
    await app.act(() async {});
    await tester.pumpAndSettle();

    expect(find.byType(DevicesScreen), findsOneWidget);
  });

  testApp('a session that has already ended is no error', (tester, app) async {
    await openLaptop(app);
    app.server.commandRefusal = ('notFound', const {});

    await app.submit();
    await app.waitFor(find.byType(DevicesScreen));
  });

  testApp('a device that is ended only partly says so and can be repeated', (
    tester,
    app,
  ) async {
    await openLaptop(app);
    app.server.before = (request) async {
      if (app.server.terminated.isNotEmpty) app.server.isOnline = false;
    };

    await app.submit();

    expect(find.text('Server unavailable'), findsOneWidget);
    expect(
      find.text('Not every session of this device has ended'),
      findsOneWidget,
    );
    expect(
      find.text('1 of 2 have ended. The device may still be signed in.'),
      findsOneWidget,
    );

    app.server
      ..before = null
      ..isOnline = true;
    await app.submit();
    await app.waitFor(find.byType(DevicesScreen));
    expect(app.server.terminated, [_session(1), _session(2)]);
  });

  testApp('without a connection no device is ended', (tester, app) async {
    await openLaptop(app);
    await app.goOffline();

    await app.submit();

    expect(find.text('Server connection needed'), findsOneWidget);
    expect(app.server.requests, isNot(contains(_command)));
  });

  testApp('sign-out without unsent records asks nothing', (tester, app) async {
    await openData(app);

    await app.tap(find.text('Sign out'));
    await app.waitFor(find.text('Server address'));

    expect(app.server.sessions, isEmpty);
    // The address and the login are ready for the next time.
    expect(find.text('vektor.example.org'), findsOneWidget);
    expect(find.text('alex'), findsOneWidget);
  });

  testApp('sign-out with unsent records warns first', (tester, app) async {
    await openData(app);
    app.server.isOnline = false;
    await tester.runAsync(() async {
      for (var i = 0; i < 3; i++) {
        final id = CommandId.random(SecureRandomSource());
        await app.session.engine.record(UpdateSettings(id));
      }
    });

    // Two presses open one screen.
    await tester.runAsync(() async {
      await tester.tap(find.text('Sign out'));
      await tester.tap(find.text('Sign out'));
    });
    await app.waitFor(find.byType(SignOutScreen));
    expect(find.text('3 unsent records will be lost'), findsOneWidget);
    await app.tap(find.text('Stay signed in'));
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(SignOutScreen), findsNothing);
    expect(find.byType(DataScreen), findsOneWidget);
    expect(await tester.runAsync(app.session.db.countUnsent), 3);

    await app.tap(find.text('Sign out'));
    await app.waitFor(find.byType(SignOutScreen));
    await app.tap(find.text('Sign out and lose them'));
    await app.waitFor(find.text('Server address'));
    expect(app.storage.databases, isEmpty);
  });

  /// A sign-out that a new record has stopped.
  Future<void> stopSignOut(WidgetTester tester, AppHarness app) async {
    await openData(app);
    final session = app.session;
    // In real time, like the database.
    await tester.runAsync(() async {
      unawaited(
        app.auth.states
            .firstWhere((state) => state is SigningOut)
            .then(
              (_) => session.db.enqueue(
                UpdateSettings(CommandId.random(SecureRandomSource())),
              ),
            ),
      );
    });

    await app.tap(find.text('Sign out'));
    await app.waitFor(find.byType(SignOutScreen));
    expect(find.text('1 unsent record will be lost'), findsOneWidget);
  }

  testApp('a record made during the sign-out is asked about', (
    tester,
    app,
  ) async {
    await stopSignOut(tester, app);

    await app.tap(find.text('Stay signed in'));
    await app.waitFor(find.byType(MainScreen));
    expect(app.server.sessions, isNotEmpty);
  });

  testApp('the arrow back keeps the session, the system one the records', (
    tester,
    app,
  ) async {
    await stopSignOut(tester, app);
    final calls = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        calls.add(call.method);

        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );

    // Closes the app: there is nothing below this screen.
    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(calls, contains('SystemNavigator.pop'));
    expect(app.auth.state, isA<SignOutStopped>());
    expect(app.storage.databases, isNotEmpty);

    await app.tap(find.byTooltip('Back'));
    await app.waitFor(find.byType(MainScreen));
    expect(app.server.sessions, isNotEmpty);
  });

  testApp('a sign-out that takes long shows it', (tester, app) async {
    await openData(app);
    final answer = Completer<void>();
    app.server.before = (request) async {
      if (request.endsWith('/logout')) await answer.future;
    };

    await app.tap(find.text('Sign out'));
    await app.waitFor(find.text('Signing out'));

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    answer.complete();
    await app.waitFor(find.text('Server address'));
  });

  testApp('the end of the session closes the open screens', (
    tester,
    app,
  ) async {
    await openLaptop(app);

    app.server.end('alex', 'sessionTerminated');
    await app.waitFor(find.text('Server address'));

    expect(find.byType(EndDeviceScreen), findsNothing);
    expect(app.storage.databases, isEmpty);
  });

  /// Every screen of the phase that is reached without a special state.
  Future<void> walk(
    WidgetTester tester,
    AppHarness app,
    Future<void> Function(String screen) check,
  ) async {
    app.server.users['alex'] = (password: 'temporary', isTemporary: true);
    await check('sign-in');
    await app.signIn(withPassword: 'temporary');
    await check('new password');
    app.server.users['alex'] = (password: password, isTemporary: false);
    app.server.rows = [
      sessionRow(_session(1), deviceId: _laptop, name: 'Компьютер с Windows'),
      sessionRow(
        _session(2),
        deviceId: sessionOfForced(app).deviceId.value,
        name: 'Телефон Android',
      ),
    ];
    await tester.runAsync(
      () => app.auth.changePassword(password, 'another horse'),
    );
    await app.waitFor(find.byType(MainScreen));
    await check('feed');
    await app.tap(find.byIcon(Icons.more_horiz_rounded));
    await app.waitFor(find.byIcon(Icons.chevron_right_rounded));
    await check('more');
    // After the accounts, the notifications, the import, the templates and the
    // settings.
    await app.tap(find.byIcon(Icons.chevron_right_rounded).at(5));
    await app.waitFor(find.text('Телефон Android'));
    await check('devices');
    await app.tap(find.byType(TextButton).first);
    await app.waitFor(find.byType(EndDeviceScreen));
    await check('end device');
    final context = tester.element(find.byType(EndDeviceScreen));
    unawaited(
      Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => const SignOutScreen(count: 21)),
      ),
    );
    await app.waitFor(find.byType(SignOutScreen));
    await check('sign-out');
  }

  for (final (name, language, size, textScale) in [
    ('a small phone', 'ru', const Size(320, 568), 1.0),
    ('a large font', 'ru', const Size(390, 844), 2.0),
    ('a wide window', 'ru', const Size(1440, 900), 1.0),
    ('a low window', 'ru', const Size(900, 360), 1.3),
    ('a small phone, a large font', 'ru', const Size(320, 568), 2.0),
    ('a small phone, Ukrainian', 'uk', const Size(320, 568), 2.0),
    ('a small phone, English', 'en', const Size(320, 568), 2.0),
  ]) {
    testApp('the texts fit: $name', (tester, app) async {
      await app.show(
        locale: Locale(language),
        size: size,
        textScale: textScale,
      );

      // An overflow fails the test by itself.
      await walk(tester, app, (screen) async {
        // Ukrainian: with the real letters below, see [expectContrast].
        if (language != 'uk') {
          await expectLater(tester, meetsGuideline(textContrastGuideline));
        }

        if (language != 'en') {
          expect(find.textContaining(RegExp('[А-я]')), findsWidgets);
        }
      });
    });
  }

  testApp('every control has a name and a size to touch', (tester, app) async {
    final semantics = tester.ensureSemantics();
    await app.show();

    await walk(tester, app, (screen) async {
      await expectLater(
        tester,
        meetsGuideline(labeledTapTargetGuideline),
        reason: screen,
      );
      await expectLater(
        tester,
        meetsGuideline(iOSTapTargetGuideline),
        reason: screen,
      );
    });
    semantics.dispose();
  });

  testApp('the fields have their labels', (tester, app) async {
    final semantics = tester.ensureSemantics();
    await app.show();

    for (final label in ['Server address', 'Login', 'Password']) {
      expect(
        tester.getSemantics(app.field(label)),
        isSemantics(
          label: label,
          isTextField: true,
          isObscured: label == 'Password',
          hasTapAction: true,
        ),
      );
    }
    semantics.dispose();
  });

  testApp('on a wide window Tab goes through the menu, then the section', (
    tester,
    app,
  ) async {
    app.server
      ..addAccount('Card', minor: 98020)
      ..editFeed = withForecast;
    await app.show(size: const Size(1440, 900));
    await app.signIn();
    await app.waitFor(find.byType(PayoutRoad));

    final isInMenu = <bool>[];
    for (var i = 0; i < 12; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      isInMenu.add(
        FocusManager.instance.primaryFocus!.context!
                .findAncestorWidgetOfExactType<SideBar>() !=
            null,
      );
    }

    expect(isInMenu, [for (var i = 0; i < 12; i++) i < 5]);
  });

  // The last one: the real letters stay for the whole file.
  testApp('the texts have contrast: Ukrainian', (tester, app) async {
    await loadNunito(tester);
    await app.show(
      locale: const Locale('uk'),
      size: const Size(320, 568),
      textScale: 2,
    );

    await walk(
      tester,
      app,
      (screen) => expectTextsReadable(tester, reason: screen),
    );
  });
}

Session sessionOfForced(AppHarness app) =>
    (app.auth.state as PasswordChangeNeeded).session;
