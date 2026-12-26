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
const _deviceC = '5a0e6c2b-1f4d-4b7e-9a3c-7d8e9f0a1b2c';
const _maxWait = Duration(seconds: 25);
const _answerTimeout = Duration(seconds: 10);

/// A client of the user with [userId].
class _Device {
  _Device(this.userId, ApiClient api, Clock clock, [MemoryReplicaStore? store])
    : store = store ?? MemoryReplicaStore(clock) {
    engine = SyncEngine(
      api: api,
      store: this.store,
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

/// The way of one device to the server.
class _Network extends http.BaseClient {
  _Network(this._inner);

  final http.Client _inner;
  var isOnline = true;

  /// The answer to the first try of every command is lost.
  var losesFirstAnswers = false;

  /// The bodies of the commands, each time they were sent.
  final commands = <String>[];
  var syncs = 0;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    if (!isOnline) throw http.ClientException('No connection');

    if (request.method == 'GET') syncs++;
    if (request is! http.Request || request.url.path != '/v1/commands') {
      return _inner.send(request);
    }

    final isFirst = !commands.contains(request.body);
    commands.add(request.body);
    final response = await _inner.send(request);
    if (!losesFirstAnswers || !isFirst) return response;

    await response.stream.drain<void>();
    throw http.ClientException('Connection reset');
  }
}

/// The pauses after a failed request, by their seconds.
class _Pauses {
  final _timers = {
    for (final seconds in [2, 4, 8, 16, 32, 60])
      seconds: HeldTimers(Duration(seconds: seconds)),
  };

  Future<void> run(Future<void> Function() body) => _timers.values.fold(
    body,
    (body, timers) =>
        () => timers.run(body),
  )();

  /// Waits for the pause of [seconds], the only one.
  Future<void> waitFor(int seconds) async {
    await _timers[seconds]!.waitFor(1);
    expect(_timers.values.where((timers) => timers.active > 0), hasLength(1));
  }

  void end() {
    for (final timers in _timers.values) {
      timers.fire();
    }
  }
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

  ApiClient apiOf(LoginResult session, [http.Client? network]) =>
      ApiClient(url, network ?? client, token: session.token);

  Future<_Device> device(
    String deviceId, {
    http.Client? network,
    MemoryReplicaStore? store,
  }) async {
    final session = await signIn(_password, deviceId);

    return _Device(
      session.user.id,
      apiOf(session, network),
      server.clock,
      store,
    );
  }

  /// Creates anna with an account and returns the id of it.
  Future<String> createAccount() async {
    await server.createUser('anna', _password);
    final phone = await device(deviceA);
    final eur = currencies['EUR']!;
    await phone.engine.submit(
      UpdateSettings(
        CommandId.random(server.random),
        primaryCurrency: eur,
        timeZone: 'Europe/Berlin',
      ),
    );
    final result = await phone.engine.submit(
      CreateAccount(
        CommandId.random(server.random),
        name: 'Card',
        type: AccountType.everyday,
        currencyRole: CurrencyRole.primary,
        balance: Money(100000, eur),
      ),
    );

    return (result.result! as Map)['accountId'] as String;
  }

  RecordTransaction expense(String accountId, int minor) => RecordTransaction(
    CommandId.random(server.random),
    accountId: accountId,
    amount: Money(-minor, currencies['EUR']!),
    occurredAt: server.clock.now(),
    intent: EntryIntent.everyday,
  );

  /// Of the expenses that the server has, smallest first.
  Future<List<Object?>> amounts() async => [
    for (final row in await server.rows(
      "SELECT -amount FROM transactions WHERE kind <> 'discrepancy' ORDER BY 1",
    ))
      row.single,
  ];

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

  test('S-28: records made offline reach the server once and another device, '
      'also when every answer is lost', () async {
    final card = await createAccount();
    final network = _Network(client);
    final phone = await device(deviceA, network: network);
    final laptop = await device(deviceB);
    unawaited(laptop.engine.run());
    await waits.waitFor(1);
    final pauses = _Pauses();

    network.isOnline = false;
    late Future<FlushReport> report;
    await pauses.run(() async {
      for (var i = 1; i <= 5; i++) {
        await phone.engine.record(expense(card, i));
      }
      report = phone.engine.flush();
    });
    await pauses.waitFor(2);
    network
      ..isOnline = true
      ..losesFirstAnswers = true;
    pauses.end();

    for (final seconds in [4, 2, 2, 2, 2]) {
      await pauses.waitFor(seconds);
      pauses.end();
    }

    expect((await report).sent, 5);
    expect(network.commands, hasLength(10));
    expect(network.commands.toSet(), hasLength(5));
    expect(await amounts(), [1, 2, 3, 4, 5]);
    // Much sooner than in the minute that it may take.
    await laptop.engine.status
        .firstWhere((_) => laptop.store.rowsOf('transactions').length == 5)
        .timeout(_answerTimeout);
  });

  test('S-28c: offline an expense by hand is sent later, a payout, a plan, a '
      'review and an import are refused and change nothing', () async {
    final card = await createAccount();
    final eur = currencies['EUR']!;
    CommandId id() => CommandId.random(server.random);
    final setup = await device(deviceA);
    await setup.engine.record(
      RecordTransaction(
        id(),
        accountId: card,
        amount: Money(-5000, eur),
        occurredAt: server.clock.now(),
        intent: EntryIntent.review,
      ),
    );
    await setup.engine.flush();
    final day = LocalDate.parse(
      server.clock.now().toIso8601String().substring(0, 10),
    );
    final transactionId =
        (await server.rows(
              "SELECT id::text FROM transactions WHERE amount = -5000",
            )).single.single!
            as String;

    final network = _Network(client);
    final phone = await device(deviceA, network: network);
    final pauses = _Pauses();
    unawaited(pauses.run(phone.engine.run));
    await waits.waitFor(1);
    network.isOnline = false;
    server.clock.advance(_maxWait);
    waits.fire();
    await phone.engine.status
        .firstWhere((status) => !status.online)
        .timeout(_answerTimeout);
    Future<Object?> state() async => (await server.rows('''
      SELECT (SELECT rev FROM users), (SELECT count(*) FROM applied_commands),
        (SELECT count(*) FROM transactions), (SELECT count(*) FROM imports)
    ''')).single;
    final before = '${await state()}';

    for (final command in [
      ConfirmPayout(
        id(),
        expectedDate: day,
        amount: Money(162020, eur),
        actualDate: day,
        closingMarks: const [],
      ),
      AddPlanItem(
        id(),
        data: PeopleLine(Money(30000, eur)),
        effectiveFrom: day,
      ),
      Assign(
        id(),
        transactionId: transactionId,
        assignment: const LargeOther(),
        expectStatus: ExpectedStatus.waiting,
      ),
      ImportStatement(
        id(),
        ImportRequest(
          accountId: card,
          fileName: 'december.csv',
          fileHash: 'a' * 64,
          period: (from: day, to: day),
          lines: [
            ImportLine(
              lineNo: 2,
              amount: Money(-2360, eur),
              occurredOn: day,
              statementLine: 'Grocery store',
            ),
          ],
          templateId: id().value,
        ),
      ),
    ]) {
      await expectLater(
        phone.engine.submit(command),
        throwsA(isA<ConnectionNeeded>()),
        reason: '${command.runtimeType}',
      );
    }
    expect(network.commands, isEmpty);
    expect(phone.store.outbox, isEmpty);

    await phone.engine.record(expense(card, 30));
    expect(phone.store.outbox, hasLength(1));
    expect('${await state()}', before);

    network.isOnline = true;
    pauses.end();
    await phone.engine.status
        .firstWhere((_) => phone.store.outbox.isEmpty)
        .timeout(_answerTimeout);
    expect(await amounts(), [30, 5000]);
  });

  test('S-28a: only a device offline for more than 30 days says how many '
      'records were sent', () async {
    final card = await createAccount();

    for (final (days, count, isLong) in [
      (31, 40, true),
      (30, 1, false),
      (2, 1, false),
    ]) {
      final network = _Network(client);
      final phone = await device(deviceA, network: network);
      unawaited(phone.engine.run());
      await waits.waitFor(1);
      await phone.engine.stop();
      waits.fire();
      final before = (await amounts()).length;
      network.isOnline = false;
      final pauses = _Pauses();
      late Future<FlushReport> report;
      await pauses.run(() async {
        for (var i = 1; i <= count; i++) {
          await phone.engine.record(expense(card, i));
        }
        report = phone.engine.flush();
      });
      await pauses.waitFor(2);

      server.clock.advance(Duration(days: days));
      network.isOnline = true;
      pauses.end();

      final FlushReport(:sent, :wasLongOffline) = await report;
      expect((sent, wasLongOffline), (count, isLong), reason: '$days days');
      expect(await amounts(), hasLength(before + count));
    }
  });

  test('S-28e: a record without a connection is sent again after 2, 4, ... '
      '60 s and applied once', () async {
    final card = await createAccount();
    final network = _Network(client);
    final phone = await device(deviceA, network: network);
    final pauses = _Pauses();
    network.isOnline = false;
    late Future<FlushReport> report;
    await pauses.run(() async {
      await phone.engine.record(expense(card, 1));
      await phone.engine.record(expense(card, 2));
      report = phone.engine.flush();
    });

    for (final seconds in [2, 4, 8, 16, 32, 60]) {
      await pauses.waitFor(seconds);
      pauses.end();
    }
    await pauses.waitFor(60);
    network.isOnline = true;
    pauses.end();

    expect((await report).sent, 2);
    expect(network.commands, hasLength(2));
    expect(await amounts(), [1, 2]);
  });

  test('S-28d: the latest of two changes of a setting wins everywhere, also on '
      'a new device', () async {
    await server.createUser('anna', _password);
    final phone = await device(deviceA);
    final laptop = await device(deviceB);
    unawaited(phone.engine.run());
    unawaited(laptop.engine.run());
    await waits.waitFor(2);

    await phone.engine.submit(settings(language: Language.en));
    await laptop.engine.submit(settings(language: Language.ru));

    await phone.hasLanguage('ru');
    await laptop.hasLanguage('ru');

    final start =
        (await server.rows('SELECT rev FROM users')).single.single! as int;
    await server.rows('''
      INSERT INTO sessions
        (id, token_hash, user_id, temporary, created_at, last_seen_at)
      SELECT gen_random_uuid(), sha256(n::text::bytea), u.id, false, now(),
        now()
      FROM users u, generate_series(1, 2500) n
    ''');
    await server.rows('''
      INSERT INTO change_log (user_id, rev, entity, entity_id, op)
      SELECT user_id, $start + row_number() OVER (), 'sessions', id, 'upsert'
      FROM sessions WHERE device_id IS NULL
    ''');
    await server.rows('UPDATE users SET rev = rev + 2500');
    final network = _Network(client);
    final tablet = await device(_deviceC, network: network);
    unawaited(tablet.engine.run());

    await tablet.hasLanguage('ru');
    expect(tablet.store.rowsOf('sessions').length, greaterThan(2500));
    // The fourth one waits for the next change.
    expect(network.syncs, inInclusiveRange(3, 4));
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

  test('AC-150: a session ended elsewhere loses its records, an idle one '
      'keeps them', () async {
    final card = await createAccount();
    final phone = await device(deviceA);

    for (final (isIdle, sent) in [
      (false, <int>[]),
      (true, [7]),
    ]) {
      final network = _Network(client);
      final laptop = await device(deviceB, network: network);
      network.isOnline = false;
      await laptop.engine.record(expense(card, 7));
      await laptop.engine.stop();

      if (isIdle) {
        server.clock.advance(const Duration(days: 90));
      } else {
        await phone.engine.submit(
          TerminateSession(
            CommandId.random(server.random),
            sessionId: await server.sessionId('anna', deviceB),
          ),
        );
      }

      network.isOnline = true;
      final report = await laptop.engine.flush();
      expect(report.sent, 0);
      if (!isIdle) await laptop.wiped.future.timeout(_answerTimeout);
      // A wipe goes on after the answer of `flush`.
      await pumpEventQueue();
      expect(laptop.wiped.isCompleted, !isIdle);
      expect(await amounts(), isEmpty);

      if (isIdle) {
        final again = await device(deviceB, store: laptop.store);
        expect((await again.engine.flush()).sent, 1);
      }
      expect(await amounts(), sent);
    }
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
