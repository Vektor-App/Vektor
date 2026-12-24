import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

const annaDevice = '9b2d7c1a-6e5f-4a3b-8c9d-1e2f3a4b5c6d';

typedef _User = ({String password, bool isTemporary});

/// The answers of the server to one app. The real one is in the e2e tests.
class FakeServer {
  late final http.Client client = MockClient(_answer);

  final users = <String, _User>{};

  /// The tokens of open sessions with their logins.
  final sessions = <String, String>{};

  /// Why a session that is not open has ended. `sessionTerminated` if unknown.
  final ended = <String, String>{};

  /// Every request as `method path`, in their order.
  final requests = <String>[];

  /// The ids of the commands that were applied, by login.
  final commands = <String, List<String>>{};
  final terminated = <String>[];

  /// False: no answer, and nothing is done.
  var isOnline = true;

  /// The next answer to this request is lost, after everything is done.
  String? losesAnswerTo;

  /// Runs before each request is handled.
  Future<void> Function(String request)? before;

  /// Runs after each request is handled, before its answer is sent.
  Future<void> Function(String request)? beforeAnswer;

  /// The answer to sign-in and to a change of the password instead of the usual.
  (int, String, Map<String, Object?>)? refusal;

  /// The rows of the first sync.
  var rows = <Map<String, Object?>>[];

  /// The code of the refusal of every command.
  String? commandRefusal;

  Completer<void> _change = Completer();

  /// Ends the wait of the sync requests.
  void wake() {
    _change.complete();
    _change = Completer();
  }

  void end(String login, String reason) {
    for (final token in [...sessions.keys]) {
      if (sessions[token] == login) {
        sessions.remove(token);
        ended[token] = reason;
      }
    }

    wake();
  }

  Future<http.Response> _answer(http.Request request) async {
    final name = '${request.method} ${request.url.path}';
    requests.add(name);
    await before?.call(name);
    if (!isOnline) throw http.ClientException('Connection refused');

    final response = await _handle(name, request);
    await beforeAnswer?.call(name);
    if (losesAnswerTo == name) {
      losesAnswerTo = null;
      throw http.ClientException('Connection reset');
    }

    return response;
  }

  Future<http.Response> _handle(String name, http.Request request) async {
    final body = request.body.isEmpty
        ? const <String, Object?>{}
        : jsonDecode(request.body) as Map<String, Object?>;
    final isPassword = name.endsWith('/login') || name.endsWith('/password');
    if (refusal case (final status, final code, final params) when isPassword) {
      return _error(status, code, params);
    }

    if (name == 'POST /v1/auth/login') return _login(body);

    final token = request.headers['authorization']?.split(' ').last;
    http.Response? refuse() => sessions.containsKey(token)
        ? null
        : _error(401, ended[token] ?? 'sessionTerminated');
    if (refuse() case final refusal?) return refusal;

    final login = sessions[token]!;
    final user = users[login]!;

    switch (name) {
      case 'POST /v1/auth/logout':
        sessions.remove(token);

        return http.Response('', 204);
      case 'POST /v1/auth/password':
        if (body['current'] != user.password) {
          return _error(422, 'wrongPassword');
        }
        users[login] = (password: body['next']! as String, isTemporary: false);

        return http.Response('', 204);
    }

    if (user.isTemporary) return _error(403, 'passwordChangeRequired');

    if (name == 'POST /v1/commands') {
      if (commandRefusal case final code?) return _error(422, code);

      if (body['type'] == 'terminateSession') {
        final payload = body['payload']! as Map<String, Object?>;
        terminated.add(payload['sessionId']! as String);
      }
      (commands[login] ??= []).add(body['id']! as String);

      return _json({'rev': 1, 'result': null});
    }

    final query = request.url.queryParameters;
    if (query['since'] == '0' && rows.isNotEmpty) {
      return _json({
        'rev': 1,
        'changes': [
          for (final row in rows)
            {'entity': 'sessions', 'id': row['id'], 'op': 'upsert', 'row': row},
        ],
        'hasMore': false,
      });
    }

    if (query['wait'] != '0') await _change.future;

    return refuse() ??
        _json({
          'rev': int.parse(query['since']!),
          'changes': const <Object>[],
          'hasMore': false,
        });
  }

  http.Response _login(Map<String, Object?> body) {
    final login = body['login']! as String;
    final user = users[login];
    if (user == null || body['password'] != user.password) {
      return _error(401, 'wrongCredentials');
    }

    final token = 'token-${ended.length}-${sessions.length}-$login';
    sessions[token] = login;

    return _json({
      'token': token,
      'user': {'id': annaDevice, 'login': login},
      'mustChangePassword': user.isTemporary,
    });
  }
}

http.Response _json(Object body) => http.Response.bytes(
  utf8.encode(jsonEncode(body)),
  200,
  headers: {'content-type': 'application/json'},
);

http.Response _error(
  int status,
  String code, [
  Map<String, Object?> params = const {},
]) => http.Response(jsonEncode({'code': code, 'params': params}), status);

Map<String, Object?> sessionRow(
  String id, {
  required String deviceId,
  String name = 'Phone',
  String lastSeenAt = '2026-12-20T10:00:00.000Z',
}) => {
  'id': id,
  'device_id': deviceId,
  'device_name': name,
  'created_at': '2026-12-01T10:00:00.000Z',
  'last_seen_at': lastSeenAt,
};
