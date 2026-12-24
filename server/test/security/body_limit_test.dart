import 'dart:convert';
import 'dart:io';

import 'package:shelf/shelf.dart';
import 'package:shelf/shelf_io.dart' as shelf_io;
import 'package:test/test.dart';
import 'package:vektor_server/src/http/body_limit.dart';

import '../support/auth_harness.dart';

const _mebibyte = 1024 * 1024;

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
    final server = await shelf_io.serve(handler, 'localhost', 0);
    final client = HttpClient();

    try {
      final request = await client.post('localhost', server.port, path);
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
  }
}
