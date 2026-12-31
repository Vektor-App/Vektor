import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter/widgets.dart' show Locale;
import 'package:flutter_test/flutter_test.dart' show TestWidgetsFlutterBinding;
import 'package:test/test.dart';
import 'package:vektor_app/src/capture/watched_apps.dart';
import 'package:vektor_app/src/local/auth.dart';
import 'package:vektor_app/src/local/capture_control.dart';
import 'package:vektor_app/src/local/server_url.dart';
import 'package:vektor_app/testing.dart';
import 'package:vektor_core/testing.dart';

import '../support/fake_server.dart';
import '../support/test_storage.dart';

const _password = 'correct horse';
const _bank = 'com.bank';
const _shop = 'com.shop';

/// The engine of the capture, as the other one sees it.
class _Capture implements CaptureControl {
  final calls = <String>[];

  @override
  Future<void> pause() async => calls.add('pause');

  @override
  void resume() => calls.add('resume');

  @override
  void stopped() => calls.add('stopped');
}

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  late TestStorage storage;
  late FakeServer server;
  late FakeNotificationChannel channel;
  late _Capture capture;

  setUp(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    storage = TestStorage();
    server = FakeServer()
      ..users['anna'] = (password: _password, isTemporary: false)
      ..users['boris'] = (password: _password, isTemporary: false);
    channel = FakeNotificationChannel()..setAccess(isGranted: true);
    capture = _Capture();
  });
  tearDown(() => storage.delete());

  /// The app after a start, as `main` puts it together.
  Future<Auth> start() async {
    final apps = WatchedApps(channel, capture: capture);
    final auth = Auth(
      server.client,
      FakeClock(DateTime.utc(2026, 12, 24)),
      SeededRandomSource(7),
      () async {},
      capture: capture,
      clearCaught: apps.forget,
    );
    await auth.open();
    apps.follow(auth.state);
    final states = auth.states.listen(apps.follow);
    addTearDown(() async {
      await states.cancel();
      if (auth.state case SignedIn(:final session)) {
        await session.engine.stop();
        await session.db.close();
      }
    });

    return auth;
  }

  Future<void> signIn(Auth auth, {String login = 'anna'}) => auth.signIn(
    serverUrl: ServerUrl.parse('https://vektor.example.org'),
    login: login,
    password: _password,
    deviceName: 'Phone',
  );

  Future<void> until(bool Function() isTrue) async {
    final waited = Stopwatch()..start();

    while (!isTrue()) {
      if (waited.elapsed > const Duration(seconds: 10)) fail('Waited too long');
      await Future<void>.delayed(Duration.zero);
    }
  }

  /// In any order.
  Future<void> watches(List<String> packages) => until(() {
    bool isSame(Iterable<String> given) =>
        given.length == packages.length && given.toSet().containsAll(packages);
    final items = channel.silenceConfig?.items ?? const <SilenceItem>[];

    return isSame(channel.watchedPackages) &&
        isSame([for (final item in items) item.package]);
  });

  void post(String text) => channel.post(
    RawNotification(
      package: _bank,
      key: text,
      text: text,
      postedAt: DateTime.utc(2026, 12, 24),
      isSummary: false,
    ),
  );

  /// The user reads [_bank] on this device.
  Future<Auth> startReading() async {
    final auth = await start();
    await signIn(auth);
    server
      ..addSource(_bank, deviceId: storage.deviceId, appLabel: 'My bank')
      ..change();
    await watches([_bank]);

    return auth;
  }

  test('the apps of this device are read after the first sync', () async {
    final auth = await start();
    server
      ..addSource(
        _bank,
        deviceId: storage.deviceId,
        appLabel: 'My bank',
        silenceDays: 9,
        warningHidden: true,
      )
      ..addSource(_shop, deviceId: 'c56a4180-65aa-42ec-a945-5fd21dec0599');

    await signIn(auth);
    await watches([_bank]);

    final SilenceConfig(:language, :items) = channel.silenceConfig!;
    expect(language, 'en');
    expect(items.single.toJson(), {
      'package': _bank,
      'appLabel': 'My bank',
      'silenceDays': 9,
      'chosenAt': '2026-12-24T12:00:00.000Z',
      'warningHidden': true,
    });
  });

  test('an app that is given up is not read, the others are', () async {
    await startReading();
    capture.calls.clear();
    server
      ..addSource(_shop, deviceId: storage.deviceId)
      ..change();
    await watches([_bank, _shop]);
    post('Purchase 23.60 EUR');

    server.removeSource(_bank, storage.deviceId);
    await watches([_shop]);
    expect(channel.isEmpty, isTrue);
    expect(capture.calls, isNot(contains('stopped')));

    // Android stops the capture with the last one.
    server.removeSource(_shop, storage.deviceId);
    await watches([]);
    expect(capture.calls.last, 'stopped');
  });

  test('another language comes with the same apps', () async {
    await startReading();
    server.settings['language'] = 'ru';
    server.change();

    await until(() => channel.silenceConfig?.language == 'ru');
    expect(channel.silenceConfig!.items, hasLength(1));
  });

  test('a language of a newer version: the one of the device', () async {
    binding.platformDispatcher.localesTestValue = const [Locale('uk', 'UA')];
    addTearDown(binding.platformDispatcher.clearLocalesTestValue);
    server.settings['language'] = 'pl';

    await startReading();

    expect(channel.silenceConfig!.language, 'uk');
  });

  test('a sign-out empties everything before the data is deleted', () async {
    final auth = await startReading();
    post('Purchase 23.60 EUR');
    final files = storage.databases.length;
    channel.onWatched = (packages) {
      if (packages.isEmpty) expect(storage.databases, hasLength(files));
    };

    await auth.signOut(confirmedUnsent: true);

    expect(storage.databases, isEmpty);
    expect(channel.watchedPackages, isEmpty);
    expect(channel.silenceConfig!.items, isEmpty);
    expect(channel.isEmpty, isTrue);
    // First it uses nothing, then it is gone.
    expect(
      capture.calls.lastIndexOf('pause'),
      lessThan(capture.calls.lastIndexOf('stopped')),
    );
  });

  test('another user has none of the apps, the first one has them '
      'again', () async {
    final auth = await startReading();
    await auth.signOut(confirmedUnsent: true);
    final rows = [...server.notificationSources];
    // The server gives each user only the own ones.
    server.notificationSources.clear();
    await signIn(auth, login: 'boris');
    await until(() => (auth.state as SignedIn).session.data.isLoaded);
    expect(channel.watchedPackages, isEmpty);
    await auth.signOut(confirmedUnsent: true);

    server.notificationSources.addAll(rows);
    await signIn(auth);
    await watches([_bank]);
  });

  test('a session that has ended reads nothing', () async {
    for (final reason in ['sessionTerminated', 'sessionExpired']) {
      final auth = await startReading();
      server.end('anna', reason);
      await until(() => auth.state is SignedOut);

      expect(channel.watchedPackages, isEmpty, reason: reason);
      expect(channel.silenceConfig!.items, isEmpty, reason: reason);
    }
  });

  test('an app that was closed in the middle of a sign-out reads nothing '
      'after the next start', () async {
    await channel.setWatchedPackages([_bank]);

    await start();

    await watches([]);
  });

  test('data that is not loaded yet leaves the apps as they are', () async {
    final session = ((await startReading()).state as SignedIn).session;
    await session.engine.stop();
    // As an update of the app does it.
    await session.db.customStatement('UPDATE sync_state SET rev = 0');
    await session.db.close();
    final given = <List<String>>[];
    channel.onWatched = given.add;
    server.isOnline = false;

    final next = ((await start()).state as SignedIn).session;
    await next.data.notificationSources.first;
    await next.data.settings.first;
    await next.engine.status.firstWhere((status) => !status.online);

    expect(next.data.isLoaded, isFalse);
    expect(given, isEmpty);

    server.isOnline = true;
    server.wake();
    await until(() => given.isNotEmpty);
    expect(given, [
      [_bank],
    ]);
  });

  test('before the first sync no apps are given', () async {
    final auth = await start();
    await until(() => channel.silenceConfig != null);
    server.addSource(_bank, deviceId: storage.deviceId);
    final given = <List<String>>[];
    channel.onWatched = (packages) {
      given.add(packages);
      // The password was accepted, then the connection is lost.
      server.isOnline = false;
    };

    await signIn(auth);
    final session = (auth.state as SignedIn).session;
    await session.data.notificationSources.first;
    await session.engine.status.firstWhere((status) => !status.online);

    expect(session.data.isLoaded, isFalse);
    // Of the sign-in.
    expect(given, [isEmpty]);
  });

  test('a list that Android has not taken is given again', () async {
    await startReading();
    channel.watchedError = Exception('disk full');
    server
      ..addSource(_shop, deviceId: storage.deviceId)
      ..change();
    await until(() => channel.watchedError == null);
    expect(channel.watchedPackages, [_bank]);

    // A sync that changes nothing is enough.
    server.wake();
    await watches([_bank, _shop]);
  });
}
