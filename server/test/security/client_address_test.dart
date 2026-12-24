import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:shelf/shelf_io.dart' as shelf_io;
import 'package:test/test.dart';
import 'package:vektor_server/src/http/http_api.dart';
import 'package:vektor_server/src/log.dart';
import 'package:vektor_server/src/store/sync_store.dart';

import '../support/auth_harness.dart';

const _password = 'correct horse';
const _peer = '127.0.0.1';
const _client = '203.0.113.7';

void main() {
  late AuthHarness server;

  setUp(() async => server = await AuthHarness.start());

  Future<Future<http.Response> Function(String, Object?, [String?, String?])>
  serve(String? trustedProxy) async {
    final api = HttpApi(
      checkDatabase: server.db.ping,
      auth: server.auth,
      commands: testCommandService(server.db, server.clock),
      sync: SyncStore(server.db),
      revs: server.revs,
      clock: server.clock,
      log: Log(server.clock, server.log),
      trustedProxy: trustedProxy == null ? null : InternetAddress(trustedProxy),
    );
    final listener = await shelf_io.serve(api.handler, _peer, 0);
    addTearDown(listener.close);

    return (String path, Object? body, [String? forwardedFor, String? token]) =>
        http.post(
          Uri.parse('http://$_peer:${listener.port}$path'),
          headers: {
            'x-forwarded-for': ?forwardedFor,
            if (token != null) 'authorization': 'Bearer $token',
          },
          body: jsonEncode(body),
        );
  }

  Map<String, String> login(String password) => {
    'login': 'anna',
    'password': password,
    'deviceId': deviceA,
    'deviceName': 'Phone',
  };

  test('test_xff_ignored_from_untrusted_peer', () async {
    for (final (proxy, forwardedFor, logged) in [
      (null, _client, _peer),
      ('10.10.13.2', _client, _peer),
      (_peer, _client, _client),
      (_peer, '2001:db8::1', '2001:db8::1'),
      // The proxy adds its own value at the end.
      (_peer, '198.51.100.1, $_client', _client),
      (_peer, 'unknown', _peer),
      (_peer, null, _peer),
    ]) {
      await server.rows('DELETE FROM auth_events');
      await server.rows('DELETE FROM login_throttle');
      final post = await serve(proxy);
      final reply = await post(
        '/v1/auth/login',
        login('wrong horse'),
        forwardedFor,
      );
      expect(reply.statusCode, 401);

      expect(await server.rows('SELECT ip FROM auth_events'), [
        [logged],
      ], reason: '$proxy $forwardedFor');
    }
  });

  test('another X-Forwarded-For does not get around the limit', () async {
    await server.createUser('anna', _password);

    for (final proxy in [null, _peer]) {
      await server.rows('DELETE FROM login_throttle');
      final post = await serve(proxy);

      for (var i = 0; i < 5; i++) {
        final reply = await post(
          '/v1/auth/login',
          login('wrong horse'),
          '203.0.113.$i',
        );
        expect(reply.statusCode, 401);
      }

      final reply = await post(
        '/v1/auth/login',
        login(_password),
        '203.0.113.9',
      );
      expect(reply.statusCode, 429);
    }
  });

  test('every event of a request has the address', () async {
    await server.createUser('anna', _password);
    await server.rows('DELETE FROM auth_events');
    final first = await server.sessionId('anna', deviceA);
    final post = await serve(_peer);

    Future<String> token() async {
      final reply = await post('/v1/auth/login', login(_password), _client);

      return (jsonDecode(reply.body) as Map<String, Object?>)['token']!
          as String;
    }

    final a = await token();
    await post(
      '/v1/commands',
      {
        'id': server.random.uuid(),
        'type': 'terminateSession',
        'payload': {'sessionId': first},
      },
      _client,
      a,
    );
    await token();

    for (var i = 0; i < 6; i++) {
      await post(
        '/v1/auth/password',
        {'current': 'wrong horse', 'next': 'another horse'},
        _client,
        a,
      );
    }

    server.clock.advance(const Duration(minutes: 15));
    await post(
      '/v1/auth/password',
      {'current': _password, 'next': 'another horse'},
      _client,
      a,
    );
    await post('/v1/auth/logout', null, _client, a);

    expect(await server.rows('SELECT kind, ip FROM auth_events ORDER BY id'), [
      ['login_ok', _client],
      // By the command.
      ['session_ended', _client],
      ['login_ok', _client],
      for (var i = 0; i < 5; i++) ['password_failed', _client],
      ['login_locked', _client],
      ['password_changed', _client],
      // The other sign-in, then the logout.
      ['session_ended', _client],
      ['session_ended', _client],
    ]);
  });
}
