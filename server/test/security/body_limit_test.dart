import 'dart:convert';
import 'dart:io';

import 'package:shelf/shelf.dart';
import 'package:shelf/shelf_io.dart' as shelf_io;
import 'package:test/test.dart';
import 'package:vektor_server/src/http/body_limit.dart';
import 'package:vektor_server/src/limits.dart';

import '../support/auth_harness.dart';

const _mebibyte = 1024 * 1024;

// Not localhost: the server would take its IPv6 address and the client could
// reach another program with the same port on the IPv4 one.
const _host = '127.0.0.1';

void main() {
  /// Sends [length] bytes: [body] and spaces after it.
  Future<int> post(
    Handler handler,
    String path,
    int length, {
    required bool isChunked,
    String body = '{}',
    String? token,
  }) async {
    final server = await shelf_io.serve(handler, _host, 0);
    final client = HttpClient();

    try {
      final request = await client.post(_host, server.port, path);
      if (token != null) request.headers.set('authorization', 'Bearer $token');
      if (!isChunked) request.contentLength = length;
      request.add(utf8.encode(body.padRight(length)));
      final response = await request.close();
      await response.drain<void>();

      return response.statusCode;
    } finally {
      client.close(force: true);
      await server.close(force: true);
    }
  }

  for (final isChunked in [false, true]) {
    final kind = isChunked ? 'without a length' : 'with a length';

    test('test_body_limit_413: $kind', () async {
      final server = await AuthHarness.start();
      await server.createUser('anna', 'correct horse');
      final token = await server.token('anna', 'correct horse');
      final before = await server.dump();

      Future<int> login(int length) => post(
        server.handler,
        '/v1/auth/login',
        length,
        isChunked: isChunked,
        body: jsonEncode({
          'login': 'boris',
          'password': 'correct horse',
          'deviceId': deviceA,
          'deviceName': 'Phone',
        }),
      );

      expect(await login(_mebibyte + 1), 413);
      expect(
        await post(
          server.handler,
          '/v1/auth/password',
          _mebibyte + 1,
          isChunked: isChunked,
          body: jsonEncode({
            'current': 'correct horse',
            'next': 'another horse',
          }),
          token: token,
        ),
        413,
      );
      expect(await server.dump(), before);

      expect(await login(_mebibyte), 401);
    });

    test('S-16f: only an import can be larger: $kind', () async {
      final server = await AuthHarness.start();
      await server.createUser('anna', 'correct horse');
      final token = await server.token('anna', 'correct horse');
      const money = {'minor': 100000, 'currency': 'EUR'};
      await server.command(token, 'updateSettings', {
        'primaryCurrency': 'EUR',
        'timeZone': 'Etc/UTC',
      });
      final account = await server.command(token, 'createAccount', {
        'name': 'Card',
        'type': 'everyday',
        'currencyRole': 'primary',
        'balance': money,
      });
      final template = server.random.uuid();
      await server.rows('''
        INSERT INTO templates (user_id, id, kind, body, version)
        SELECT id, '$template', 'statement', '{}', 1 FROM users
      ''');
      final statement = {
        'accountId': (account.json!['result']! as Map)['accountId'],
        'fileName': 'statement.csv',
        'fileHash': 'a1' * 32,
        'period': {'from': '2026-12-01', 'to': '2026-12-31'},
        'lines': <Object>[],
        'balance': {
          'amount': {'minor': 1, 'currency': 'EUR'},
          'date': '2026-12-01',
        },
        'templateId': template,
        'signatureInvalidAccepted': false,
      };
      Map<String, Object?> command(String type, Object payload) => {
        'id': server.random.uuid(),
        'type': type,
        'payload': payload,
      };
      final before = await server.dump();
      Future<int> send(String path, int length, Object body, {String? by}) =>
          post(
            server.handler,
            path,
            length,
            isChunked: isChunked,
            body: body is String ? body : jsonEncode(body),
            token: by ?? token,
          );

      const commands = '/v1/commands';
      const preview = '/v1/import/preview';
      final settings = command('updateSettings', {'language': 'en'});
      final import = command('importStatement', statement);
      for (final (path, length, body) in [
        (commands, _mebibyte + 1, settings),
        // The last of two types counts.
        (
          commands,
          _mebibyte + 1,
          jsonEncode(settings)
              .replaceFirst('"type"', '"type":"importStatement","type"'),
        ),
        // The type is only in the payload, or after it.
        (
          commands,
          _mebibyte + 1,
          command('updateSettings', {'type': 'importStatement'}),
        ),
        (
          commands,
          _mebibyte + 1,
          {'payload': statement, 'type': 'importStatement', 'id': template},
        ),
        // Not even JSON: it is not parsed.
        (commands, _mebibyte + 1, 'importStatement'),
        (commands, 16 * _mebibyte + 1, import),
        (preview, 16 * _mebibyte + 1, statement),
      ]) {
        expect(await send(path, length, body), 413, reason: '$path $length');
      }
      expect(await server.dump(), before);

      // Whoever has no session cannot send much.
      for (final path in [commands, preview]) {
        expect(await send(path, 2 * _mebibyte, import, by: 'x'), 401);
      }

      expect(await send(commands, _mebibyte, settings), 200);
      expect(await send(preview, 16 * _mebibyte, statement), 200);
      expect(await send(commands, 16 * _mebibyte, import), 200);
    });

    test('a path can have its own body limit: $kind', () async {
      final handler = const Pipeline()
          .addMiddleware(bodyLimit(byPath: {'/large': 2 * _mebibyte}))
          .addHandler((request) async {
            await request.read().drain<void>();

            return Response.ok(null);
          });

      Future<int> send(String path, int length) =>
          post(handler, path, length, isChunked: isChunked);

      expect(await send('/large', 2 * _mebibyte), 200);
      expect(await send('/large', 2 * _mebibyte + 1), 413);
      expect(await send('/other', _mebibyte + 1), 413);
    });

    test(
      'a client that sends on after the limit gets the 413: $kind',
      () async {
        var handled = 0;
        final handler = const Pipeline().addMiddleware(bodyLimit()).addHandler((
          request,
        ) async {
          await request.read().drain<void>();
          handled++;

          return Response.ok(null);
        });

        for (var i = 0; i < 20; i++) {
          final sender = await _Sender.connect(handler);
          await sender.start(isChunked ? null : 4 * _mebibyte);

          for (var sent = 0; sent < 4 * _mebibyte; sent += _Sender.piece) {
            await sender.send(isChunked: isChunked);
          }
          if (isChunked) await sender.finish();

          expect(await sender.answer(), startsWith('HTTP/1.1 413 '));
        }

        expect(handled, 0);
      },
    );

    test('a body that goes on and on is cut off: $kind', () async {
      final sender = await _Sender.connect(_reader);
      await sender.start(isChunked ? null : 200 * _mebibyte);
      var sent = 0;

      try {
        while (sent < 200 * _mebibyte) {
          await sender.send(isChunked: isChunked);
          sent += _Sender.piece;
        }
      } on SocketException {
        // The server has closed the connection.
      }

      // What the server reads, and what the buffers of the system hold.
      expect(sent, lessThan(maxBodyBytes + maxDiscardedBytes + 16 * _mebibyte));
    });

    test('a client that stops after the limit gets the 413: $kind', () async {
      final sender = await _Sender.connect(_reader);
      await sender.start(isChunked ? null : 2 * _mebibyte);

      for (var sent = 0; sent <= _mebibyte; sent += _Sender.piece) {
        await sender.send(isChunked: isChunked);
      }

      expect(
        await sender.answer().timeout(discardTimeout * 2),
        startsWith('HTTP/1.1 413 '),
      );
    });
  }
}

final _reader = const Pipeline().addMiddleware(bodyLimit()).addHandler((
  request,
) async {
  await request.read().drain<void>();

  return Response.ok(null);
});

/// A client that reads the answer only after it has sent everything. If the
/// server closes the connection with bytes unread, the answer is lost.
class _Sender {
  _Sender._(this._socket);

  static const piece = 64 * 1024;
  static final _bytes = List.filled(piece, 0x20);

  static Future<_Sender> connect(Handler handler) async {
    final server = await shelf_io.serve(handler, _host, 0);
    addTearDown(() => server.close(force: true));
    final socket = await Socket.connect(_host, server.port);
    addTearDown(socket.destroy);
    // An error of the connection is seen in send and answer.
    socket.done.ignore();

    return _Sender._(socket);
  }

  final Socket _socket;

  Future<void> start(int? length) => _write(
    'POST / HTTP/1.1\r\nhost: localhost\r\n'
    '${length == null ? 'transfer-encoding: chunked' : 'content-length: $length'}'
    '\r\n\r\n',
  );

  Future<void> send({required bool isChunked}) {
    if (isChunked) _socket.write('${piece.toRadixString(16)}\r\n');
    _socket.add(_bytes);
    if (isChunked) _socket.write('\r\n');

    return _socket.flush();
  }

  Future<void> finish() => _write('0\r\n\r\n');

  Future<String> answer() async => utf8.decode(await _socket.first);

  Future<void> _write(String text) {
    _socket.write(text);

    return _socket.flush();
  }
}
