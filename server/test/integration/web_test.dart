import 'dart:io';

import 'package:shelf/shelf.dart';
import 'package:test/test.dart';
import 'package:vektor_core/testing.dart';
import 'package:vektor_server/src/http/http_api.dart';
import 'package:vektor_server/src/log.dart';
import 'package:vektor_server/src/store/sync_store.dart';

import '../support/auth_harness.dart';

/// `docs/deploy.md` §3, Web build.
const _headers = {
  'content-security-policy':
      "default-src 'none'; script-src 'self' 'wasm-unsafe-eval'; "
      "worker-src 'self' blob:; style-src 'self' 'unsafe-inline'; "
      "img-src 'self' data: blob:; font-src 'self'; connect-src 'self'; "
      "manifest-src 'self'; base-uri 'none'; form-action 'none'; "
      "frame-ancestors 'none'",
  'cross-origin-opener-policy': 'same-origin',
  'cross-origin-embedder-policy': 'require-corp',
  'cross-origin-resource-policy': 'same-origin',
  'strict-transport-security': 'max-age=31536000',
  'x-content-type-options': 'nosniff',
  'referrer-policy': 'no-referrer',
};

/// A log that cannot be written the first time, so a handler throws.
class _BrokenOnce implements StringSink {
  var _isBroken = true;

  @override
  void writeln([Object? _ = '']) {
    if (!_isBroken) return;

    _isBroken = false;
    throw StateError('no space left');
  }

  @override
  Object? noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late StringSink output;
  late bool isDatabaseUp;
  late HttpApi Function() createApi;

  setUp(() async {
    final root = Directory.systemTemp.createTempSync('vektor_web');
    addTearDown(() => root.deleteSync(recursive: true));
    File('${root.path}/secret.txt').writeAsStringSync('outside');

    final web = Directory('${root.path}/web/canvaskit')
      ..createSync(recursive: true);
    File('${web.parent.path}/index.html').writeAsStringSync('the page');
    File('${web.parent.path}/main.dart.js').writeAsStringSync('the script');
    File('${web.path}/canvaskit.wasm').writeAsStringSync('the module');

    output = StringBuffer();
    isDatabaseUp = true;
    final server = await AuthHarness.start();
    final clock = FakeClock(DateTime.utc(2026, 12, 24));
    createApi = () => HttpApi(
      checkDatabase: () async {
        if (!isDatabaseUp) throw StateError('down');
      },
      auth: server.auth,
      commands: testCommandService(server.db, clock),
      sync: SyncStore(server.db),
      revs: server.revs,
      clock: clock,
      log: Log(clock, output),
      web: web.parent,
    );
  });

  Future<Response> send(
    String method,
    String path, {
    Map<String, String>? headers,
  }) async => createApi().handler(
    Request(method, Uri.parse('http://localhost$path'), headers: headers),
  );

  void expectHeaders(Response response, {required String cacheControl}) {
    expect(response.headers, containsPair('cache-control', cacheControl));

    for (final MapEntry(:key, :value) in _headers.entries) {
      expect(response.headers, containsPair(key, value));
    }
  }

  for (final (path, type, body) in [
    ('/', 'text/html', 'the page'),
    ('/index.html', 'text/html', 'the page'),
    ('/main.dart.js', 'text/javascript', 'the script'),
    ('/canvaskit/canvaskit.wasm', 'application/wasm', 'the module'),
    // Unknown paths outside /v1/.
    ('/plan/2027?tab=1', 'text/html', 'the page'),
    ('/canvaskit', 'text/html', 'the page'),
    ('/..%2Fsecret.txt', 'text/html', 'the page'),
  ]) {
    test('GET $path is $body with the security headers', () async {
      final response = await send('GET', path);

      expect(response.statusCode, 200);
      expect(response.headers['content-type'], type);
      expect(await response.readAsString(), body);
      expectHeaders(response, cacheControl: 'no-cache');
    });
  }

  for (final (method, path, cacheControl) in [
    ('GET', '/v1/unknown', 'no-store'),
    ('GET', '/v1/', 'no-store'),
    // Flutter would parse the page as a font.
    ('GET', '/fonts/notosansjp/missing.woff2', 'no-cache'),
    ('POST', '/v1/unknown', 'no-store'),
    ('POST', '/', 'no-cache'),
    ('DELETE', '/main.dart.js', 'no-cache'),
  ]) {
    test('$method $path is 404 with the security headers', () async {
      final response = await send(method, path);

      expect(response.statusCode, 404);
      expect(await response.readAsString(), isNot(contains('the page')));
      expectHeaders(response, cacheControl: cacheControl);
    });
  }

  test('a refused token is 401 with the security headers', () async {
    final response = await send(
      'POST',
      '/v1/auth/logout',
      headers: {'authorization': 'Bearer unknown'},
    );

    expect(response.statusCode, 401);
    expectHeaders(response, cacheControl: 'no-store');
  });

  test('health that is up has the security headers', () async {
    final up = await send('GET', '/health');
    expect(up.statusCode, 200);
    expectHeaders(up, cacheControl: 'no-store');
  });

  test('health that is down has the security headers', () async {
    isDatabaseUp = false;

    final down = await send('GET', '/health');
    expect(down.statusCode, 503);
    expectHeaders(down, cacheControl: 'no-store');
  });

  test('an unexpected error is 500 with the security headers', () async {
    isDatabaseUp = false;
    output = _BrokenOnce();

    final response = await send('GET', '/health');
    expect(response.statusCode, 500);
    expectHeaders(response, cacheControl: 'no-cache');
  });

  test('an unchanged file is 304 with the security headers', () async {
    final etag = (await send('GET', '/main.dart.js')).headers['etag']!;

    final response = await send(
      'GET',
      '/main.dart.js',
      headers: {'if-none-match': etag},
    );
    expect(response.statusCode, 304);
    expectHeaders(response, cacheControl: 'no-cache');
  });
}
