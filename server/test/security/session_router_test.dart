import 'package:shelf/shelf.dart';
import 'package:test/test.dart';
import 'package:vektor_core/vektor_core.dart';
import 'package:vektor_server/src/auth/auth_context.dart';
import 'package:vektor_server/src/http/session_router.dart';

import '../support/auth_harness.dart';

void main() {
  test('a new route runs only with a session', () async {
    final server = await AuthHarness.start();
    await server.createUser('anna', 'correct horse');
    final token = await server.token('anna', 'correct horse');
    final users = <String>[];
    Future<Response> run(Request request, AuthContext auth) async {
      users.add(auth.userId.value);

      return Response(204);
    }

    final router = SessionRouter(server.auth)
      ..post('/new', run)
      ..get('/read', run);

    Future<Response> send(
      String path, [
      String? token,
      String method = 'POST',
    ]) async => router.handler(
      Request(
        method,
        Uri.parse('http://localhost$path'),
        headers: {if (token != null) 'authorization': 'Bearer $token'},
      ),
    );

    final refused = throwsA(
      isA<DomainError>().having(
        (e) => e.code,
        'code',
        DomainErrorCode.sessionTerminated,
      ),
    );
    await expectLater(send('/new'), refused);
    await expectLater(send('/new', 'unknown'), refused);
    await expectLater(send('/read', null, 'GET'), refused);
    await expectLater(send('/read', 'unknown', 'GET'), refused);
    expect(users, isEmpty);

    expect((await send('/new', token)).statusCode, 204);
    final id = (await server.rows('SELECT id::text FROM users')).single.single;
    expect(users, [id]);
    expect((await send('/read', token, 'GET')).statusCode, 204);
    expect(users, [id, id]);

    expect((await send('/unknown')).statusCode, 404);
  });
}
