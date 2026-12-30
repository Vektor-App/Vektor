import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:test/test.dart';
import 'package:vektor_app/src/local/auth.dart';
import 'package:vektor_app/src/local/local_db.dart';
import 'package:vektor_app/src/local/original_notification.dart';
import 'package:vektor_app/src/local/server_url.dart';
import 'package:vektor_app/src/local/session_prefs.dart';
import 'package:vektor_app/src/local/sign_out.dart';
import 'package:vektor_app/testing.dart';
import 'package:vektor_core/testing.dart';
import 'package:vektor_core/vektor_core.dart';
import 'package:vektor_sync/vektor_sync.dart';

import '../support/fake_server.dart';
import '../support/test_storage.dart';

const _password = 'correct horse';
const _otherAnna = '7d444840-9dc0-41d1-b245-5ffdce74fad2';
const _logout = 'POST /v1/auth/logout';
const _sync = 'GET /v1/sync';
const _command = 'POST /v1/commands';

final _address = ServerUrl.parse('https://vektor.example.org');
final _random = SeededRandomSource(7);

Command _record() => UpdateSettings(CommandId.random(_random));

final _original = OriginalNotification(
  sourceRef: '3f2504e0-4f89-41d3-9a0c-0305e82c3301',
  package: 'com.bank',
  key: 'key',
  text: 'Purchase 23.60 EUR',
  postedAt: DateTime.utc(2026, 12, 23),
  isRecognized: true,
);

void main() {
  late TestStorage storage;
  late FakeServer server;
  late List<String> log;
  late FakeFileAccess files;
  late FakeNotificationChannel notifications;

  setUp(() async {
    storage = TestStorage();
    server = FakeServer()
      ..users['anna'] = (password: _password, isTemporary: false)
      ..users['boris'] = (password: _password, isTemporary: false);
    log = [];
    files = FakeFileAccess();
    notifications = FakeNotificationChannel()..setAccess(isGranted: true);
    await notifications.setWatchedPackages([_original.package]);
    final print = debugPrint;
    debugPrint = (message, {wrapWidth}) => log.add('$message');
    addTearDown(() => debugPrint = print);
  });
  tearDown(() => storage.delete());

  /// The app after a start.
  Future<Auth> start() async {
    final auth = Auth(
      server.client,
      FakeClock(DateTime.utc(2026, 12, 24)),
      _random,
      files.deleteCopies,
      clearCaught: notifications.clear,
    );
    await auth.open();
    addTearDown(() async {
      if (auth.state case SignedIn(:final session)) {
        await session.engine.stop();
        await session.db.close();
      }
    });

    return auth;
  }

  Future<void> signIn(
    Auth auth, {
    String login = 'anna',
    String password = _password,
  }) => auth.signIn(
    serverUrl: _address,
    login: login,
    password: password,
    deviceName: 'Phone',
  );

  Future<T> become<T extends AuthState>(Auth auth) async => auth.state is T
      ? auth.state as T
      : await auth.states
                .firstWhere((state) => state is T)
                .timeout(const Duration(seconds: 10))
            as T;

  Future<Session> signedIn(Auth auth) async {
    await signIn(auth);

    return (await become<SignedIn>(auth)).session;
  }

  /// The bank shows one, and nobody takes it.
  void post(String text) => notifications.post(
    RawNotification(
      package: _original.package,
      key: text,
      text: text,
      postedAt: _original.postedAt,
      isSummary: false,
    ),
  );

  /// Completes when the server has got [name] once more.
  Future<void> request(String name) {
    final got = Completer<void>();
    server.before = (request) async {
      if (request == name && !got.isCompleted) got.complete();
    };

    return got.future.timeout(const Duration(seconds: 10));
  }

  group('sign-in', () {
    test('opens the data, syncs and is there after a restart', () async {
      server.rows = [sessionRow(annaDevice, deviceId: annaDevice)];
      final auth = await start();
      expect(auth.state, isA<SignedOut>());

      final session = await signedIn(auth);

      final devices = await session.devices.firstWhere((d) => d.isNotEmpty);
      expect(devices.single.name, 'Phone');
      expect((await start()).state, isA<SignedIn>());
    });

    test('without a server keeps the address and the login', () async {
      server.isOnline = false;
      await expectLater(
        signIn(await start()),
        throwsA(isA<ServerUnavailable>()),
      );

      final SignedOut(:serverUrl, :login) = (await start()).state as SignedOut;
      expect(serverUrl, _address);
      expect(login, 'anna');
      expect(storage.keyring, isEmpty);
      expect(storage.databases, isEmpty);
    });

    test('without a keyring lasts until the app is closed', () async {
      storage.removeKeyring();
      final auth = await start();

      final session = await signedIn(auth);
      await session.engine.submit(_record());
      server.isOnline = false;
      await session.engine.record(_record());

      expect(server.commands['anna'], hasLength(1));
      final next = await start();
      expect((next.state as SignedOut).login, 'anna');
      // The record waits for the next sign-in.
      expect(storage.databases, isNotEmpty);
      server.isOnline = true;
      expect(files.deletions, 0);
      await auth.signOut(confirmedUnsent: true);
      expect(auth.state, isA<SignedOut>());
      expect(storage.databases, isEmpty);
      expect(files.deletions, 1);
    });

    // A password may have been typed into the field of the login.
    test('that is refused keeps no login', () async {
      final auth = await start();
      await expectLater(
        signIn(auth, login: 'my secret'),
        throwsA(isA<DomainError>()),
      );

      expect((await start()).state, isA<SignedOut>());
      expect(((await start()).state as SignedOut).login, isNull);
    });
  });

  group('a temporary password', () {
    setUp(() {
      server.users['anna'] = (password: 'temporary', isTemporary: true);
    });

    test('has to be replaced, then the sync goes on', () async {
      final auth = await start();
      await signIn(auth, password: 'temporary');
      final state = auth.state as PasswordChangeNeeded;
      expect(state.temporaryPassword, 'temporary');
      auth
        ..pause()
        ..resume();
      expect(server.requests, isNot(contains(_sync)));

      final synced = request(_sync);
      await auth.changePassword('temporary', _password);

      expect(auth.state, isA<SignedIn>());
      await synced;
    });

    test('is asked for after a restart', () async {
      await signIn(await start(), password: 'temporary');

      final auth = await start();

      final state = await become<PasswordChangeNeeded>(auth);
      expect(state.temporaryPassword, isNull);
    });

    test('is asked for after a restart without a connection', () async {
      final first = await start();
      await signIn(first, password: 'temporary');
      server.isOnline = false;
      final auth = await start();
      expect(auth.state, isA<PasswordChangeNeeded>());

      server.isOnline = true;
      await auth.changePassword('temporary', _password);
      final SignedIn(:session) = auth.state as SignedIn;
      await session.engine.stop();
      await session.db.close();

      expect((await start()).state, isA<SignedIn>());
    });

    /// The app was closed with the password still to be changed.
    Future<void> close() async {
      final auth = await start();
      await signIn(auth, password: 'temporary');
      await (auth.state as PasswordChangeNeeded).session.db.close();
    }

    test('that is changed already is found out at the start', () async {
      await close();
      // The answer to the change was lost.
      server.users['anna'] = (password: _password, isTemporary: false);

      final auth = await start();
      expect(auth.state, isA<PasswordChangeNeeded>());
      final SignedIn(:session) = await become<SignedIn>(auth);

      await session.engine.stop();
      await session.db.close();
      server.isOnline = false;
      expect((await start()).state, isA<SignedIn>());
    });

    test('that is still in use is asked about once and stays', () async {
      await close();
      server.requests.clear();
      final asked = Completer<void>();
      server.beforeAnswer = (request) async => asked.complete();

      final auth = await start();
      final state = auth.state;
      await asked.future;
      await pumpEventQueue();

      // The same screen, with what was typed there.
      expect(auth.state, same(state));
      expect(server.requests, [_sync]);
    });

    test('whose session has ended is closed at the start', () async {
      for (final reason in ['sessionExpired', 'sessionTerminated']) {
        await close();
        server.end('anna', reason);

        await become<SignedOut>(await start());

        final isKept = reason == 'sessionExpired';
        expect(files.deletions, isKept ? 0 : 1);
        expect(storage.databases, isKept ? isNotEmpty : isEmpty);
        expect(storage.keyring, isEmpty);
      }
    });

    test(
      'that is changed during a stopped sign-out is not asked for',
      () async {
        final auth = await start();
        await signIn(auth, password: 'temporary');
        final session = (auth.state as PasswordChangeNeeded).session;
        final isChanged = Completer<void>();
        final answer = Completer<void>();
        server.beforeAnswer = (request) async {
          if (!request.endsWith('/password')) return;

          isChanged.complete();
          await answer.future;
        };
        final change = auth.changePassword('temporary', _password);
        await isChanged.future;
        final sub = auth.states.listen((state) {
          if (state is! SigningOut) return;

          // The new record is counted only after the answer has come.
          unawaited(
            session.db.transaction(() async {
              await session.db.enqueue(_record());
              answer.complete();
              await change;
            }),
          );
        });
        await auth.signOut(confirmedUnsent: false);
        await sub.cancel();
        expect(auth.state, isA<SignOutStopped>());

        auth.staySignedIn();

        await become<SignedIn>(auth);
      },
    );

    test('of the next user stays when a late answer comes', () async {
      server.users['boris'] = (password: 'temporary', isTemporary: true);
      final auth = await start();
      await signIn(auth, password: 'temporary');
      final isChanged = Completer<void>();
      final answer = Completer<void>();
      server.beforeAnswer = (request) async {
        if (!request.endsWith('/password')) return;

        isChanged.complete();
        await answer.future;
      };
      final change = auth.changePassword('temporary', _password);
      await isChanged.future;
      await auth.signOut(confirmedUnsent: true);
      await signIn(auth, login: 'boris', password: 'temporary');

      answer.complete();
      await change;

      expect(auth.state, isA<PasswordChangeNeeded>());
      server.isOnline = false;
      expect((await start()).state, isA<PasswordChangeNeeded>());
    });

    test('that the administrator has set is known offline too', () async {
      server.users['anna'] = (password: _password, isTemporary: false);
      final auth = await start();
      final asked = request(_sync);
      await signedIn(auth);
      await asked;
      server
        ..users['anna'] = (password: 'temporary', isTemporary: true)
        ..wake();
      await become<PasswordChangeNeeded>(auth);
      await pumpEventQueue();

      server.isOnline = false;
      expect((await start()).state, isA<PasswordChangeNeeded>());
    });

    test('whose session has ended leads to the sign-in', () async {
      for (final reason in ['sessionTerminated', 'sessionExpired']) {
        final auth = await start();
        await signIn(auth, password: 'temporary');
        server.end('anna', reason);

        await expectLater(
          auth.changePassword('temporary', _password),
          throwsA(isA<DomainError>()),
        );

        expect(auth.state, isA<SignedOut>());
        final isKept = reason == 'sessionExpired';
        expect(storage.databases, isKept ? isNotEmpty : isEmpty);
      }
    });
  });

  test('after a lost answer the new password is the current one', () async {
    final auth = await start();
    await signedIn(auth);
    server.losesAnswerTo = 'POST /v1/auth/password';
    await expectLater(
      auth.changePassword(_password, 'first new one'),
      throwsA(isA<ServerUnavailable>()),
    );
    server.requests.clear();

    // One attempt for one press: the wrong ones are counted.
    await expectLater(
      auth.changePassword(_password, 'second new one'),
      throwsA(isA<DomainError>()),
    );
    expect(
      server.requests.where((request) => request.endsWith('/password')),
      hasLength(1),
    );

    await auth.changePassword('first new one', 'second new one');
    expect(server.users['anna']!.password, 'second new one');
  });

  test('a pause ends the wait for changes until the app is back', () async {
    final auth = await start();
    final asked = request(_sync);
    final session = await signedIn(auth);
    await asked;
    // Joins the wait that is open.
    final waiting = session.engine.run();

    auth.pause();
    await waiting.timeout(const Duration(seconds: 10));
    server.requests.clear();
    server.wake();
    await pumpEventQueue();

    expect(server.requests, isEmpty);
    final askedAgain = request(_sync);
    auth.resume();
    await askedAgain;
  });

  test('a session without a readable address or login is signed out', () async {
    await signedIn(await start());

    for (final key in ['serverUrl', 'login']) {
      final file = SharedPreferencesAsync();
      final value = (await file.getString(key))!;
      await file.remove(key);

      expect((await start()).state, isA<SignedOut>(), reason: key);

      await file.setString(key, value);
    }
  });

  group('an expired session', () {
    /// Leaves one unsent record of anna and nobody signed in.
    Future<(Auth, Command)> expire() async {
      final auth = await start();
      final session = await signedIn(auth);
      server.isOnline = false;
      final record = _record();
      await session.db.saveOriginal(_original, record);
      await session.engine.record(record);
      server
        ..isOnline = true
        ..end('anna', 'sessionExpired');
      auth.pause();
      await session.engine.stop();
      if (auth.state is SignedIn) auth.resume();

      final state = await become<SignedOut>(auth);
      expect(state.serverUrl, _address);
      expect(state.login, 'anna');
      expect(storage.keyring, isEmpty);

      return (auth, record);
    }

    test('S-2k: keeps the records, they are sent after the sign-in', () async {
      final (auth, record) = await expire();
      expect(server.commands, isEmpty);

      final sent = request(_command);
      await signIn(auth);
      await sent;

      final SignedIn(:session) = auth.state as SignedIn;
      await session.engine.stop();
      expect(server.commands, {
        'anna': [record.id.value],
      });
      expect((await session.data.originals()).single.text, _original.text);
    });

    test('another user gets none of the caught notifications', () async {
      post('Purchase 23.60 EUR');
      final (auth, _) = await expire();
      expect(notifications.isEmpty, isTrue);

      // Android goes on catching.
      post('Purchase 45.00 EUR');
      server.isOnline = false;
      await expectLater(
        signIn(auth, login: 'boris'),
        throwsA(isA<ServerUnavailable>()),
      );
      server.isOnline = true;
      await signIn(auth, login: 'boris');

      expect(auth.state, isA<SignedIn>());
      expect(notifications.isEmpty, isTrue);
      post('Purchase 60.00 EUR');
      expect(notifications.isEmpty, isFalse);
    });

    test('nobody is signed in while they cannot be deleted', () async {
      final (auth, _) = await expire();
      post('Purchase 45.00 EUR');
      notifications.clearError = Exception('disk full');

      await signIn(auth, login: 'boris');
      expect(auth.state, isA<StartFailed>());

      notifications.clearError = null;
      await auth.open();
      expect(auth.state, isA<SignedOut>());
      await signIn(auth, login: 'boris');
      expect(notifications.isEmpty, isTrue);
    });

    test('shows and sends nothing to another user', () async {
      final (auth, record) = await expire();

      await signIn(auth, login: 'boris');

      final SignedIn(:session) = auth.state as SignedIn;
      expect(await session.db.countUnsent(), 0);
      expect(await session.data.originals(), isEmpty);
      await session.engine.flush();
      expect(server.commands, isEmpty);

      await auth.signOut(confirmedUnsent: false);
      final sent = request(_command);
      await signIn(auth);
      await sent;
      await (auth.state as SignedIn).session.engine.stop();
      expect(server.commands['anna'], [record.id.value]);
    });
  });

  group('the login of a deleted user that somebody else has now', () {
    /// anna's session has expired, and she has deleted her account elsewhere.
    Future<Auth> replaceAnna({
      required Future<void> Function(Session session) before,
    }) async {
      final auth = await start();
      final session = await signedIn(auth);
      await before(session);
      server.isOnline = false;
      final record = _record();
      await session.db.saveOriginal(_original, record);
      server
        ..isOnline = true
        ..end('anna', 'sessionExpired');
      auth.pause();
      await session.engine.stop();
      if (auth.state is SignedIn) auth.resume();
      await become<SignedOut>(auth);
      expect(storage.databases, isNotEmpty);
      server.userIds['anna'] = _otherAnna;

      return auth;
    }

    Future<void> expectNothingLeft(Auth auth) async {
      // Before anything has come from the server.
      server.losesSync = true;
      await signIn(auth);
      final SignedIn(:session) = auth.state as SignedIn;

      expect(await session.db.countUnsent(), 0);
      expect(await session.data.originals(), isEmpty);
      expect(await session.db.select(session.db.users).get(), isEmpty);
      expect((await session.db.watchFeed().first).feed, isNull);
      expect(session.db.rev, 0);
      await session.engine.flush();
      expect(server.commands, isEmpty);
    }

    test('gets nothing of the old one', () async {
      final auth = await replaceAnna(before: (_) => request(_sync));

      await expectNothingLeft(auth);
      expect(files.deletions, 1);
    });

    test('gets nothing when the first sync never came', () async {
      server.losesSync = true;
      final auth = await replaceAnna(before: (_) async {});
      server.losesSync = false;

      await expectNothingLeft(auth);
    });

    test('gets nothing from a version that did not save the owner', () async {
      final auth = await replaceAnna(
        before: (session) async {
          await session.db
              .watchRows(session.db.users, (row) => row)
              .firstWhere((rows) => rows.isNotEmpty);
          await session.db.customStatement('DELETE FROM data_owner');
        },
      );

      await expectNothingLeft(auth);
    });

    test('is not signed in while the data cannot be deleted', () async {
      final auth = await replaceAnna(before: (_) => request(_sync));
      await storage.setWritable(isWritable: false);
      addTearDown(() => storage.setWritable(isWritable: true));

      await signIn(auth);
      expect(auth.state, isA<StartFailed>());
      expect((await start()).state, isA<StartFailed>());

      await storage.setWritable(isWritable: true);
      await auth.open();
      final SignedIn(:session) = auth.state as SignedIn;
      expect(await session.db.countUnsent(), 0);
      expect(server.commands, isEmpty);
    });
  });

  test('the records of an unknown owner are kept', () async {
    final db = await LocalDb.open(_address, 'anna', const SystemClock());
    final record = _record();
    await db.enqueue(record);
    await db.close();
    final auth = await start();

    final sent = request(_command);
    await signIn(auth);
    await sent;
    await (auth.state as SignedIn).session.engine.stop();

    expect(server.commands['anna'], [record.id.value]);
  });

  test('a session ended elsewhere deletes everything', () async {
    final auth = await start();
    final session = await signedIn(auth);
    await request(_sync);
    server.isOnline = false;
    await session.engine.record(_record());
    post('Purchase 23.60 EUR');
    server
      ..isOnline = true
      ..end('anna', 'sessionTerminated');

    final state = await become<SignedOut>(auth);
    expect(notifications.isEmpty, isTrue);

    expect(state.login, 'anna');
    expect(storage.databases, isEmpty);
    expect(storage.keyring, isEmpty);
    expect((await start()).state, isA<SignedOut>());
  });

  group('sign-out', () {
    /// Signed in, with [count] records that the server has not got.
    Future<(Auth, Session)> offline([int count = 3]) async {
      final auth = await start();
      final session = await signedIn(auth);
      server.isOnline = false;
      for (var i = 0; i < count; i++) {
        await session.engine.record(_record());
      }

      return (auth, session);
    }

    test('ends the session, then deletes the data, then the token', () async {
      final auth = await start();
      await signedIn(auth);
      post('Purchase 23.60 EUR');
      server.before = (request) async {
        if (request != _logout) return;

        expect(auth.state, isA<SigningOut>());
        expect(storage.databases, isNotEmpty);
        expect(storage.keyring, isNotEmpty);
      };

      await auth.signOut(confirmedUnsent: false);

      expect(server.sessions, isEmpty);
      expect(server.requests.last, _logout);
      expect(auth.state, isA<SignedOut>());
      expect((auth.state as SignedOut).login, 'anna');
      expect(storage.databases, isEmpty);
      expect(storage.keyring, isEmpty);
      expect(notifications.isEmpty, isTrue);
    });

    test('names every unsent record and loses none without a yes', () async {
      final (auth, session) = await offline();
      final db = session.db;
      // One that this version cannot read, and one that the server has refused.
      await db.customStatement(
        "INSERT INTO outbox (command_id, command) VALUES ('new', '{}')",
      );
      final refused = _record();
      await db.enqueue(refused);
      await db.markFailed(refused.id, DomainError.invalidPayload(''));
      final states = <AuthState>[];
      final sub = auth.states.listen(states.add);
      addTearDown(sub.cancel);

      await expectLater(
        auth.signOut(confirmedUnsent: false),
        throwsA(isA<UnsentRecords>().having((e) => e.count, 'count', 5)),
      );

      expect(states, isEmpty);
      expect(auth.state, isA<SignedIn>());
      expect(server.requests, isNot(contains(_logout)));
      server.isOnline = true;
      auth.pause();
      await session.engine.stop();
      auth.resume();
      await session.engine.flush();
      expect(server.commands['anna'], hasLength(3));
      expect(await db.countUnsent(), 2);
    });

    test('with a yes deletes them, also without a connection', () async {
      final (auth, _) = await offline();

      await auth.signOut(confirmedUnsent: true);

      expect(auth.state, isA<SignedOut>());
      expect(storage.databases, isEmpty);
      expect(storage.keyring, isEmpty);
      server.isOnline = true;
      expect((await start()).state, isA<SignedOut>());
      expect(server.commands, isEmpty);
    });

    test('is not held up by a session that has already ended', () async {
      for (final reason in ['sessionExpired', 'sessionTerminated']) {
        final auth = await start();
        await signedIn(auth);
        server.before = (request) async {
          if (request == _logout) server.end('anna', reason);
        };

        await auth.signOut(confirmedUnsent: false);

        expect(auth.state, isA<SignedOut>());
        expect(storage.databases, isEmpty);
      }
    });

    /// Stores a record after the others were counted.
    void recordOnceBegun(Auth auth, Session session) {
      final sub = auth.states.listen((state) {
        if (state is SigningOut) unawaited(session.db.enqueue(_record()));
      });
      addTearDown(sub.cancel);
    }

    test('asks about a record that was made at the same moment', () async {
      final auth = await start();
      final session = await signedIn(auth);
      server.isOnline = false;
      recordOnceBegun(auth, session);

      post('Purchase 23.60 EUR');
      await auth.signOut(confirmedUnsent: false);

      expect((auth.state as SignOutStopped).count, 1);
      expect(notifications.isEmpty, isFalse);
      expect(server.requests, isNot(contains(_logout)));
      final sent = request(_command);
      server.isOnline = true;
      auth.staySignedIn();
      expect((auth.state as SignedIn).session, session);
      await sent;
    });

    test('goes on after a yes to such a record', () async {
      final auth = await start();
      recordOnceBegun(auth, await signedIn(auth));
      await auth.signOut(confirmedUnsent: false);

      await auth.signOut(confirmedUnsent: true);

      expect(auth.state, isA<SignedOut>());
      expect(storage.databases, isEmpty);
    });

    test('does not bring back a session that the server has ended', () async {
      for (final reason in ['sessionTerminated', 'sessionExpired']) {
        final auth = await start();
        final session = await signedIn(auth);
        final isAsked = Completer<void>();
        final answer = Completer<void>();
        server.before = (request) async {
          if (!request.endsWith('/password')) return;

          isAsked.complete();
          await answer.future;
        };
        final change = expectLater(
          auth.changePassword(_password, 'another horse'),
          throwsA(isA<DomainError>()),
        );
        await isAsked.future;
        var isHeld = false;
        final sub = auth.states.listen((state) {
          if (state is! SigningOut || isHeld) return;

          isHeld = true;
          // The new record is counted only after the end of the session is known.
          server.end('anna', reason);
          unawaited(
            session.db.transaction(() async {
              await session.db.enqueue(_record());
              answer.complete();
              await change;
            }),
          );
        });

        await auth.signOut(confirmedUnsent: false);
        await sub.cancel();

        expect(auth.state, isA<SignedOut>());
        final isKept = reason == 'sessionExpired';
        expect(storage.databases, isKept ? isNotEmpty : isEmpty);
      }
    });

    test('is over before the data is left to the other engine', () async {
      final auth = await start();
      await signedIn(auth);
      final isAsked = Completer<void>();
      final answer = Completer<void>();
      server.before = (request) async {
        if (request != _logout) return;

        isAsked.complete();
        await answer.future;
      };
      final signOut = auth.signOut(confirmedUnsent: false);
      await isAsked.future;
      var isClosed = false;
      final close = auth.close().then((_) => isClosed = true);
      await pumpEventQueue();
      expect(isClosed, isFalse);

      answer.complete();
      await close;
      expect(auth.state, isA<SignedOut>());
      await signOut;
    });

    test('starts no sync when the app comes back meanwhile', () async {
      final auth = await start();
      await signedIn(auth);
      server.before = (request) async {
        if (request != _logout) return;

        auth
          ..pause()
          ..resume();
        await auth.open();
        expect(auth.state, isA<SigningOut>());
      };

      await auth.signOut(confirmedUnsent: false);
      auth.resume();
      await pumpEventQueue();

      expect(server.requests.last, _logout);
    });

    test('that cannot delete the data says so and can be repeated', () async {
      final (auth, _) = await offline(1);
      await storage.setWritable(isWritable: false);
      addTearDown(() => storage.setWritable(isWritable: true));

      await auth.signOut(confirmedUnsent: true);

      expect(auth.state, isA<WipeFailed>());
      expect(storage.keyring, isNotEmpty);
      await auth.signOut(confirmedUnsent: true);
      expect(auth.state, isA<WipeFailed>());

      await storage.setWritable(isWritable: true);
      await auth.signOut(confirmedUnsent: true);

      expect(auth.state, isA<SignedOut>());
      expect(storage.databases, isEmpty);
      expect(storage.keyring, isEmpty);
    });

    test('of a deleted user says so also after a repeated wipe', () async {
      final auth = await start();
      await signedIn(auth);
      await storage.setWritable(isWritable: false);
      addTearDown(() => storage.setWritable(isWritable: true));

      await auth.deleteMe(_password);
      expect(auth.state, isA<WipeFailed>());

      await storage.setWritable(isWritable: true);
      // SQLite leaves it when a change is cut off, with rows in it.
      final path = storage.databases.first.path.split('.sqlite').first;
      File('$path.sqlite-journal').writeAsStringSync('Card');
      await auth.signOut(confirmedUnsent: true);

      expect(
        auth.state,
        isA<SignedOut>()
            .having((state) => state.isDeleted, 'isDeleted', isTrue)
            .having((state) => state.login, 'login', isNull),
      );
      expect(storage.databases, isEmpty);
    });

    /// Lets nobody use the database until the returned function is called.
    Future<void Function()> hold(LocalDb db) async {
      final isHeld = Completer<void>();
      final release = Completer<void>();
      unawaited(
        db.transaction(() async {
          await db.customSelect('SELECT 1').get();
          isHeld.complete();
          await release.future;
        }),
      );
      await isHeld.future;

      return release.complete;
    }

    test('that is asked for twice is done by the first', () async {
      final auth = await start();
      final session = await signedIn(auth);
      final isAsked = Completer<void>();
      final logoutAnswer = Completer<void>();
      server.before = (request) async {
        if (request != _logout) return;

        isAsked.complete();
        await logoutAnswer.future;
      };
      final release = await hold(session.db);

      final first = auth.signOut(confirmedUnsent: false);
      final second = auth.signOut(confirmedUnsent: false);
      release();
      await second;
      await isAsked.future;
      await pumpEventQueue();

      expect(auth.state, isA<SigningOut>());
      expect(storage.keyring, isNotEmpty);
      logoutAnswer.complete();
      await first;
      expect(auth.state, isA<SignedOut>());
      expect(storage.databases, isEmpty);
      await signIn(auth);
      await pumpEventQueue();
      expect(auth.state, isA<SignedIn>());
      expect(storage.keyring, isNotEmpty);
    });

    test('leaves a session that ends meanwhile to its end', () async {
      final auth = await start();
      final session = await signedIn(auth);
      final release = await hold(session.db);
      final signOut = auth.signOut(confirmedUnsent: false);
      server.end('anna', 'sessionTerminated');
      final isEnding = become<SigningOut>(auth);
      final change = expectLater(
        auth.changePassword(_password, 'another horse'),
        throwsA(isA<SessionTerminated>()),
      );
      await isEnding;
      final left = become<SignedOut>(auth);
      release();
      await left;

      // Not before everything is deleted.
      expect(storage.databases, isEmpty);
      expect(storage.keyring, isEmpty);
      await signOut;
      await change;
      expect(server.requests, isNot(contains(_logout)));
    });

    test('deletes nothing when the records cannot be counted', () async {
      final (auth, session) = await offline(1);
      auth.pause();
      await session.engine.stop();
      await session.db.customStatement('ALTER TABLE outbox RENAME TO other');

      await expectLater(
        auth.signOut(confirmedUnsent: false),
        throwsA(isA<UnsentRecords>().having((e) => e.count, 'count', isNull)),
      );

      expect(auth.state, isA<SignedIn>());
      expect(storage.databases, isNotEmpty);
      expect(storage.keyring, isNotEmpty);
      expect(server.requests, isNot(contains(_logout)));
    });

    test('during the end of the session leaves the next user alone', () async {
      final auth = await start();
      await signedIn(auth);
      final passwordAnswer = Completer<void>();
      final logoutAnswer = Completer<void>();
      final isAsked = Completer<void>();
      server.before = (request) async {
        if (request.endsWith('/password')) await passwordAnswer.future;
        if (request != _logout) return;

        isAsked.complete();
        await logoutAnswer.future;
      };
      final change = auth.changePassword(_password, 'another horse');
      final signOut = auth.signOut(confirmedUnsent: false);
      await isAsked.future;

      // Another request finds out that the session has ended.
      server.end('anna', 'sessionTerminated');
      passwordAnswer.complete();
      await expectLater(change, throwsA(isA<SessionTerminated>()));
      // Whoever has begun to close the session also completes it.
      expect(auth.state, isA<SigningOut>());
      logoutAnswer.complete();
      await signOut;
      expect(auth.state, isA<SignedOut>());
      await signIn(auth, login: 'boris');
      await pumpEventQueue();

      expect(auth.state, isA<SignedIn>());
      expect(storage.keyring, isNotEmpty);
      expect(storage.databases, isNotEmpty);
    });
  });

  group('data that cannot be opened', () {
    late Auth auth;
    late File file;
    late List<int> good;

    setUp(() async {
      final first = await start();
      final session = await signedIn(first);
      await session.engine.stop();
      await session.db.close();
      file = storage.databases.single;
      good = file.readAsBytesSync();
      file.writeAsStringSync('not a database at all ' * 100);

      auth = await start();
      expect(auth.state, isA<StartFailed>());
    });

    test('is opened when that works again', () async {
      await auth.open();
      expect(auth.state, isA<StartFailed>());

      file.writeAsBytesSync(good);
      await auth.open();

      expect(auth.state, isA<SignedIn>());
    });

    test('that is being opened again is signed out of afterwards', () async {
      file.writeAsBytesSync(good);

      final opened = auth.open();
      final signOut = auth.signOut(confirmedUnsent: true);
      await opened;
      await signOut;

      expect(auth.state, isA<SignedOut>());
      expect(storage.databases, isEmpty);
      expect(storage.keyring, isEmpty);
      await auth.open();
      expect(auth.state, isA<SignedOut>());
    });

    test('is closed after each try', () async {
      final warnings = <String>[];
      final print = driftRuntimeOptions.debugPrint;
      driftRuntimeOptions
        ..dontWarnAboutMultipleDatabases = false
        ..debugPrint = warnings.add;
      addTearDown(() => driftRuntimeOptions.debugPrint = print);

      await auth.open();
      await auth.open();

      // drift counts the databases that are open at the same time.
      expect(warnings, isEmpty);
    });

    test('is deleted only after a yes', () async {
      expect((auth.state as StartFailed).canSignOut, isTrue);
      await expectLater(
        auth.signOut(confirmedUnsent: false),
        throwsA(isA<UnsentRecords>().having((e) => e.count, 'count', isNull)),
      );
      expect(file.existsSync(), isTrue);
      expect(auth.state, isA<StartFailed>());

      await auth.signOut(confirmedUnsent: true);

      expect(auth.state, isA<SignedOut>());
      expect(storage.databases, isEmpty);
      expect(storage.keyring, isEmpty);
      expect(server.sessions, isEmpty);
    });
  });

  test('a database that breaks during the sync is not hidden', () async {
    final auth = await start();
    final session = await signedIn(auth);
    await request(_sync);

    await session.db.customStatement('DROP TABLE sync_state');
    server.wake();

    expect(await become<StartFailed>(auth), isNotNull);
    expect(storage.databases, isNotEmpty);
  });

  test('test_password_and_token_stay_out_of_logs_and_data', () async {
    server.users['anna'] = (password: 'temporary-secret', isTemporary: true);
    final auth = await start();
    final states = <String>[];
    final sub = auth.states.listen((state) => states.add('$state'));
    addTearDown(sub.cancel);
    await signIn(auth, password: 'temporary-secret');
    await auth.changePassword('temporary-secret', 'permanent-secret');
    final session = (auth.state as SignedIn).session;
    await session.engine.record(_record());
    await session.engine.flush();
    final [token] = [...server.sessions.keys];
    await session.engine.stop();
    final data = storage.databases
        .map((file) => latin1.decode(file.readAsBytesSync()))
        .join();
    await session.db.customStatement('DROP TABLE sync_state');
    auth.resume();
    await become<StartFailed>(auth);

    expect(log, isNotEmpty);
    expect(log, everyElement(matches(r'^Error: \w+$')));
    expect(states, isNotEmpty);
    for (final secret in ['secret', token]) {
      expect(log.join('\n'), isNot(contains(secret)));
      expect(states.join('\n'), isNot(contains(secret)));
      expect(data, isNot(contains(secret)));
    }
    expect(data, contains('outbox'));
  });

  test('SessionPrefs forgets the token of another address first', () async {
    final prefs = await SessionPrefs.open(_random);
    await prefs.saveSession(
      serverUrl: _address,
      userId: '3f2504e0-4f89-41d3-9a0c-0305e82c3301',
      login: 'anna',
      token: 'token',
    );

    await prefs.saveSignIn(
      serverUrl: ServerUrl.parse('https://evil.example'),
      login: 'anna',
    );

    expect(prefs.token, isNull);
    expect((await SessionPrefs.open(_random)).token, isNull);
  });

  test('LocalDb.deleteUnopened removes the data of one user only', () async {
    for (final login in ['anna', 'boris']) {
      final db = await LocalDb.open(_address, login, const SystemClock());
      await db.enqueue(_record());
      await db.close();
    }

    await LocalDb.deleteUnopened(_address, 'anna');
    // Nothing to delete is no error.
    await LocalDb.deleteUnopened(_address, 'anna');

    final [name] = [for (final file in storage.databases) file.path];
    final db = await LocalDb.open(_address, 'boris', const SystemClock());
    addTearDown(db.close);
    expect(storage.databases.single.path, name);
    expect(await db.countUnsent(), 1);
  });
}
