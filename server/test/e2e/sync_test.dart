import 'dart:async';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:shelf/shelf_io.dart' as shelf_io;
import 'package:test/test.dart';
import 'package:vektor_core/vektor_core.dart';
import 'package:vektor_sync/testing.dart';
import 'package:vektor_sync/vektor_sync.dart';

import '../support/auth_harness.dart';
import '../support/held_timers.dart';

const _password = 'correct horse';
const _maxWait = Duration(seconds: 25);
const _answerTimeout = Duration(seconds: 10);

/// A client of the user with [userId].
class _Device {
  _Device(this.userId, ApiClient api, Clock clock)
    : store = MemoryReplicaStore(clock) {
    engine = SyncEngine(
      api: api,
      store: store,
      clock: clock,
      onWipe: () async => wiped.complete(),
      onError: (error, _) => fail('$error'),
    );
    addTearDown(engine.stop);
  }

  final String userId;
  final MemoryReplicaStore store;
  final wiped = Completer<void>();
  late final SyncEngine engine;

  /// Completes after the sync that brings [language].
  Future<void> hasLanguage(String language) => engine.status
      .firstWhere((_) => store.row('users', userId)?['language'] == language)
      .timeout(_answerTimeout);
}

void main() {
  late AuthHarness server;
  late HeldTimers waits;
  late Uri url;
  late http.Client client;

  setUp(() async {
    server = await AuthHarness.start();
    waits = HeldTimers(_maxWait);
    final listener = await waits.run(
      () => shelf_io.serve(server.handler, InternetAddress.loopbackIPv4, 0),
    );
    addTearDown(() => listener.close(force: true));
    url = Uri.parse('http://127.0.0.1:${listener.port}');
    client = http.Client();
    addTearDown(client.close);
  });

  Future<LoginResult> signIn(String password, [String deviceId = deviceA]) =>
      ApiClient(url, client).login(
        LoginRequest(
          login: 'anna',
          password: password,
          deviceId: DeviceId.parse(deviceId),
          deviceName: 'Phone',
        ),
      );

  ApiClient apiOf(LoginResult session) =>
      ApiClient(url, client, token: session.token);

  Future<_Device> device(String deviceId) async {
    final session = await signIn(_password, deviceId);

    return _Device(session.user.id, apiOf(session), server.clock);
  }

  UpdateSettings settings({Language? language, String? timeZone}) =>
      UpdateSettings(
        CommandId.random(server.random),
        language: language,
        timeZone: timeZone,
      );

  test('S-28g: nothing changes for 25 s', () async {
    await server.createUser('anna', _password);
    final phone = await device(deviceA);
    final pauses = HeldTimers(const Duration(seconds: 2));
    unawaited(pauses.run(phone.engine.run));
    await waits.waitFor(1);
    final rev = phone.store.rev;
    expect(rev, isPositive);

    server.clock.advance(_maxWait);
    waits.fire();

    // The next one waits already, without a pause in between.
    await waits.waitFor(1);
    expect(pauses.active, 0);
    expect(phone.store.rev, rev);
    expect(phone.store.lastSyncAt, server.clock.now());
  });

  test('a record of one device reaches the other', () async {
    await server.createUser('anna', _password);
    final phone = await device(deviceA);
    final laptop = await device(deviceB);
    unawaited(laptop.engine.run());
    await waits.waitFor(1);

    await phone.engine.record(settings(timeZone: 'Nowhere/City'));
    await phone.engine.record(settings(language: Language.en));
    final report = await phone.engine.flush();

    expect((report.sent, report.failed), (1, 1));
    expect(phone.store.outbox.single.failure!.params, {
      'field': 'payload.timeZone',
    });
    await laptop.hasLanguage('en');

    final result = await phone.engine.submit(settings(language: Language.ru));
    expect(result.rev, greaterThan(0));
    await laptop.hasLanguage('ru');
    expect(laptop.store.rev, result.rev);
  });

  test('a session ended by another device wipes the data', () async {
    await server.createUser('anna', _password);
    final phone = await device(deviceA);
    final laptop = await device(deviceB);
    final run = laptop.engine.run();
    await waits.waitFor(1);

    await phone.engine.submit(
      TerminateSession(
        CommandId.random(server.random),
        sessionId: await server.sessionId('anna', deviceB),
      ),
    );

    await laptop.wiped.future.timeout(_answerTimeout);
    await run;
    expect(phone.wiped.isCompleted, isFalse);
  });

  test('a temporary password is changed before the first sync', () async {
    final temporary = await server.auth.createUser('anna');
    final session = await signIn(temporary);
    expect(session.mustChangePassword, isTrue);
    final phone = _Device(session.user.id, apiOf(session), server.clock);

    await expectLater(
      phone.engine.run(),
      throwsA(
        isA<DomainError>().having(
          (e) => e.code,
          'code',
          DomainErrorCode.passwordChangeRequired,
        ),
      ),
    );

    await apiOf(session).changePassword(temporary, _password);
    unawaited(phone.engine.run());
    await waits.waitFor(1);
    expect(phone.store.row('users', session.user.id), isNotNull);

    await phone.engine.stop();
    await apiOf(session).logout();
    await expectLater(
      apiOf(session).logout(),
      throwsA(isA<SessionTerminated>()),
    );
    expect(phone.wiped.isCompleted, isFalse);
  });

  test('stop does not wait for the answer of the server', () async {
    await server.createUser('anna', _password);
    final phone = await device(deviceA);
    final run = phone.engine.run();
    await waits.waitFor(1);

    // The wait of the server goes on, the client does not need its end.
    await phone.engine.stop().timeout(_answerTimeout);
    await run;
    expect(waits.active, 1);
  });
}
