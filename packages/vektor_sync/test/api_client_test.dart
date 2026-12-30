import 'dart:async';
import 'dart:convert';

import 'package:fake_async/fake_async.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:test/test.dart';
import 'package:vektor_core/vektor_core.dart';
import 'package:vektor_sync/vektor_sync.dart';

import 'support/commands.dart';

const _token = 'secret-token';
const _password = 'correct horse';
const _id = '3f2504e0-4f89-41d3-9a0c-0305e82c3301';

final _login = LoginRequest(
  login: 'anna',
  password: _password,
  deviceId: DeviceId.parse(_id),
  deviceName: 'Phone',
);

ApiClient _client(MockClientHandler answer, {String? token = _token}) =>
    ApiClient(
      Uri.parse('https://vektor.example/'),
      MockClient(answer),
      token: token,
    );

ApiClient _answering(int status, [String body = '']) =>
    _client((_) async => http.Response(body, status));

Matcher _throwsCode(DomainErrorCode code, [Object params = anything]) =>
    throwsA(
      isA<DomainError>()
          .having((e) => e.code, 'code', code)
          .having((e) => e.params, 'params', params),
    );

String _error(String code, [Map<String, Object?> params = const {}]) =>
    jsonEncode({'code': code, 'params': params});

void main() {
  test('login sends no token and reads the answer', () async {
    late http.Request sent;
    final api = _client((request) async {
      sent = request;

      return http.Response.bytes(
        utf8.encode(
          jsonEncode({
            'token': _token,
            'user': {'id': _id, 'login': 'Анна'},
            'mustChangePassword': true,
            'news': 1,
          }),
        ),
        200,
      );
    }, token: null);

    final result = await api.login(_login);

    expect(sent.url, Uri.parse('https://vektor.example/v1/auth/login'));
    expect(sent.headers, isNot(contains('authorization')));
    expect(jsonDecode(sent.body), {
      'login': 'anna',
      'password': _password,
      'deviceId': _id,
      'deviceName': 'Phone',
    });
    expect(result.token, _token);
    expect(result.user, (id: _id, login: 'Анна'));
    expect(result.mustChangePassword, isTrue);
  });

  test('previewImport sends the lines and reads what would be done', () async {
    late http.Request sent;
    var answer =
        '{"lines": [{"lineNo": 3, "status": "hold", "news": 1}], '
        '"total": {"minor": -4500, "currency": "EUR"}}';
    final api = _client((request) async {
      sent = request;

      return http.Response(answer, 200);
    });
    final request = ImportRequest(
      accountId: _id,
      fileName: 'statement.csv',
      fileHash: 'a1' * 32,
      period: (from: LocalDate(2026, 12, 1), to: LocalDate(2026, 12, 31)),
      lines: [
        ImportLine(
          lineNo: 3,
          amount: Money(-4500, currencies['EUR']!),
          occurredOn: LocalDate(2026, 12, 15),
          statementLine: 'Кофейня',
        ),
      ],
      templateId: _id,
    );

    final preview = await api.previewImport(request);

    expect(sent.method, 'POST');
    expect(sent.url, Uri.parse('https://vektor.example/v1/import/preview'));
    expect(sent.headers, containsPair('authorization', 'Bearer $_token'));
    expect(jsonDecode(utf8.decode(sent.bodyBytes)), request.toJson());
    expect(preview.lines, [
      (lineNo: 3, status: ImportLineStatus.hold, isForReview: false),
    ]);
    expect(preview.total.minor, -4500);

    // Of a newer server, or not from the server at all.
    for (final other in ['{}', answer.replaceFirst('hold', 'split')]) {
      answer = other;
      await expectLater(
        api.previewImport(request),
        _throwsCode(DomainErrorCode.serverUnavailable),
        reason: other,
      );
    }
  });

  test('sync sends its arguments and reads the page', () async {
    late http.Request sent;
    final api = _client((request) async {
      sent = request;

      return http.Response(
        '{"rev": 9, "changes": [{"entity": "rockets", "id": "$_id", '
        '"op": "upsert", "row": {"fuel": 1}}], "hasMore": true, "news": 1}',
        200,
      );
    });

    final batch = await api.sync(
      7,
      LocalDate(2026, 12, 24),
      const Duration(seconds: 25),
    );

    expect(sent.method, 'GET');
    expect(sent.url.path, '/v1/sync');
    expect(sent.url.queryParameters, {
      'since': '7',
      'feedFor': '2026-12-24',
      'wait': '25',
    });
    expect(sent.headers, containsPair('authorization', 'Bearer $_token'));
    expect(sent.followRedirects, isFalse);
    expect(batch.rev, 9);
    expect(batch.hasMore, isTrue);
    expect(batch.changes.single.row, {'fuel': 1});
  });

  for (final (status, body, code) in [
    (401, _error('sessionExpired'), DomainErrorCode.sessionExpired),
    (401, _error('sessionTerminated'), DomainErrorCode.sessionTerminated),
    // Not from the server: the data must not be wiped.
    (401, '', DomainErrorCode.serverUnavailable),
    (401, '<html>', DomainErrorCode.serverUnavailable),
    (401, _error('unheardOf'), DomainErrorCode.serverUnavailable),
    (
      403,
      _error('passwordChangeRequired'),
      DomainErrorCode.passwordChangeRequired,
    ),
    (403, '<html>', DomainErrorCode.serverUnavailable),
    (429, _error('loginLocked'), DomainErrorCode.loginLocked),
    (429, _error('loginBusy'), DomainErrorCode.loginBusy),
    (429, '', DomainErrorCode.loginBusy),
    (429, '<html>', DomainErrorCode.loginBusy),
    (422, _error('futureDate'), DomainErrorCode.futureDate),
    // A refusal of a newer server.
    (422, _error('unheardOf'), DomainErrorCode.invalidPayload),
    (422, '', DomainErrorCode.serverUnavailable),
    (503, '', DomainErrorCode.serverUnavailable),
    (500, _error('sessionTerminated'), DomainErrorCode.serverUnavailable),
    (302, '', DomainErrorCode.serverUnavailable),
    (404, '', DomainErrorCode.serverUnavailable),
    // Too large to be ever accepted.
    (413, '', DomainErrorCode.invalidPayload),
    // The status alone does not mean that a command was applied.
    (200, '', DomainErrorCode.serverUnavailable),
    (200, '<html>', DomainErrorCode.serverUnavailable),
    (200, '[]', DomainErrorCode.serverUnavailable),
    (200, '{"rev": "7"}', DomainErrorCode.serverUnavailable),
    (204, '', DomainErrorCode.serverUnavailable),
  ]) {
    test('$status "$body" is ${code.name}', () {
      expect(
        _answering(status, body).command(testCommand(0)),
        _throwsCode(code),
      );
    });
  }

  test('an error keeps its params', () {
    const params = {'until': '2026-12-24T00:15:00.000Z'};

    expect(
      _answering(429, _error('loginLocked', params)).login(_login),
      _throwsCode(DomainErrorCode.loginLocked, params),
    );
  });

  test('a sync answer that cannot be read is no refusal', () {
    for (final body in [
      '{"rev": 1, "hasMore": false}',
      '{"rev": 1, "changes": [{"entity": "users"}], "hasMore": false}',
      // More to come, but not from another place.
      '{"rev": 0, "changes": [], "hasMore": true}',
      // Without its row.
      '{"rev": 1, "changes": [{"entity": "users", "id": "$_id", '
          '"op": "upsert"}], "hasMore": false}',
      // It cannot be skipped: the change would be lost.
      '{"rev": 1, "changes": [{"entity": "users", "id": "$_id", '
          '"op": "merge", "row": {}}], "hasMore": false}',
      '{"rev": 1, "changes": [], "hasMore": false, "feed": "x"}',
      '{"rev": 1, "changes": [], "hasMore": false, "feed": {"rev": 1',
    ]) {
      expect(
        _answering(200, body).sync(0, LocalDate(2026, 12, 24), Duration.zero),
        throwsA(isA<ServerUnavailable>()),
        reason: body,
      );
    }
  });

  test('changePassword and logout need the status 204', () async {
    await _answering(204).changePassword(_password, 'battery staple');
    await _answering(204).logout();

    // A sign-in page of a public network.
    final page = _answering(200, '<html>');
    await expectLater(
      page.changePassword(_password, 'battery staple'),
      throwsA(isA<ServerUnavailable>()),
    );
    await expectLater(page.logout(), throwsA(isA<ServerUnavailable>()));
  });

  test('deleteMe sends the password and needs the status 204', () async {
    late http.Request sent;
    var status = 204;
    final api = _client((request) async {
      sent = request;

      return http.Response('', status);
    });

    await api.deleteMe(_password);

    expect(sent.method, 'DELETE');
    expect(sent.url, Uri.parse('https://vektor.example/v1/me'));
    expect(sent.headers, containsPair('authorization', 'Bearer $_token'));
    expect(jsonDecode(sent.body), {'password': _password});

    status = 200;
    await expectLater(
      api.deleteMe(_password),
      throwsA(isA<ServerUnavailable>()),
    );
  });

  test('export gives the file as it came', () async {
    late http.Request sent;
    const file = '{"formatVersion": 1, "accounts": [{"name": "Карта"}]}';
    final api = _client((request) async {
      sent = request;

      return http.Response.bytes(utf8.encode(file), 200);
    });

    expect(await utf8.decodeStream(api.export()), file);
    expect(sent.method, 'GET');
    expect(sent.url, Uri.parse('https://vektor.example/v1/export'));
    expect(sent.headers, containsPair('authorization', 'Bearer $_token'));
  });

  test('a page of a proxy or half of the file is no export', () async {
    for (final body in ['<html>', '{}', '[]', '{"formatVersion": 1, "acc']) {
      await expectLater(
        _answering(200, body).export().toList(),
        throwsA(isA<ServerUnavailable>()),
        reason: body,
      );
    }
    await expectLater(
      _answering(401, _error('sessionTerminated')).export().toList(),
      throwsA(isA<SessionTerminated>()),
    );
  });

  test('a server without a new route is too old, not unavailable', () async {
    for (final body in ['', '<html>']) {
      final api = _answering(404, body);

      for (final send in [
        () => api.export().toList(),
        () => api.deleteMe(_password),
      ]) {
        await expectLater(send(), throwsA(isA<ServerTooOld>()));
      }
    }
  });

  test('an export has more time and can be cancelled', () {
    fakeAsync((async) {
      final api = _client((_) => Completer<http.Response>().future);
      final cancel = Completer<void>();
      final ended = <Duration>[];
      void track(Stream<List<int>> export) => export.listen(
        (_) => fail('answered'),
        onError: (Object e) {
          expect(e, isA<ServerUnavailable>());
          ended.add(async.elapsed);
        },
      );

      track(api.export(abort: cancel.future));
      track(api.export());
      async.elapse(const Duration(minutes: 1));
      cancel.complete();
      async.elapse(const Duration(minutes: 10));

      expect(ended, const [Duration(minutes: 1), Duration(minutes: 5)]);
      expect(async.pendingTimers, isEmpty);
    });
  });

  test('no error has the password or the token in its text', () async {
    final api = _client(
      (request) async => throw http.ClientException(
        '${request.headers} ${request.body}',
        request.url,
      ),
    );

    await expectLater(
      api.login(_login),
      throwsA(
        isA<ServerUnavailable>().having(
          (e) => '$e ${e.params}',
          'text',
          'DomainError serverUnavailable {}',
        ),
      ),
    );
  });

  test('a request without an answer ends after its timeout', () {
    fakeAsync((async) {
      final api = _client((_) => Completer<http.Response>().future);
      final ended = <String, Duration>{};

      void track(String name, Future<Object?> request) => unawaited(
        request.then(
          (_) => fail('answered'),
          onError: (Object e) {
            expect(e, isA<ServerUnavailable>());
            ended[name] = async.elapsed;
          },
        ),
      );

      track('command', api.command(testCommand(0)));
      track(
        'sync',
        api.sync(0, LocalDate(2026, 12, 24), const Duration(seconds: 25)),
      );
      async.elapse(const Duration(minutes: 2));

      expect(ended, {
        'command': const Duration(seconds: 30),
        'sync': const Duration(seconds: 55),
      });
      expect(async.pendingTimers, isEmpty);
    });
  });

  test('a body that stops halfway ends after the timeout too', () {
    fakeAsync((async) {
      final body = StreamController<List<int>>()..add(utf8.encode('{"rev":'));
      final api = ApiClient(
        Uri.parse('https://vektor.example'),
        MockClient.streaming(
          (_, _) async => http.StreamedResponse(body.stream, 200),
        ),
        token: _token,
      );
      Object? error;
      unawaited(
        api
            .command(testCommand(0))
            .then<void>((_) {}, onError: (Object e) => error = e),
      );

      async.elapse(const Duration(seconds: 30));

      expect(error, isA<ServerUnavailable>());
    });
  });
}
