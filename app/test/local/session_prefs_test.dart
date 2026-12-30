import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/test/test_flutter_secure_storage_platform.dart';
import 'package:flutter_secure_storage_platform_interface/flutter_secure_storage_platform_interface.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:shared_preferences_platform_interface/types.dart';
import 'package:test/test.dart';
import 'package:vektor_app/src/local/server_url.dart';
import 'package:vektor_app/src/local/session_prefs.dart';
import 'package:vektor_core/testing.dart';

const _token = 'secret-token';

void main() {
  final server = ServerUrl.parse('https://vektor.example.org');
  late Map<String, String> keyring;

  setUp(() {
    keyring = {};
    FlutterSecureStoragePlatform.instance = TestFlutterSecureStoragePlatform(
      keyring,
    );
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  });

  var starts = 0;
  Future<SessionPrefs> start() =>
      SessionPrefs.open(SeededRandomSource(starts++));

  Future<void> signIn(SessionPrefs prefs, {String login = 'anna'}) =>
      prefs.saveSession(
        serverUrl: server,
        userId: '3f2504e0-4f89-41d3-9a0c-0305e82c3301',
        login: login,
        token: _token,
      );

  Future<Map<String, Object>> plainFile() =>
      SharedPreferencesAsyncPlatform.instance!.getPreferences(
        const GetPreferencesParameters(filter: PreferencesFilters()),
        const SharedPreferencesOptions(),
      );

  test('the session is there after a restart', () async {
    final first = await start();
    expect(first.token, isNull);
    expect(first.serverUrl, isNull);
    await signIn(first);

    final second = await start();

    expect(second.token, _token);
    expect(second.serverUrl, server);
    expect(second.login, 'anna');
  });

  test('the device id is created once and stays after a sign-out', () async {
    final first = await start();
    await signIn(first);
    await first.clearToken();

    expect((await start()).deviceId, first.deviceId);
  });

  test('a sign-out removes the token and keeps the server and login', () async {
    final prefs = await start();
    await signIn(prefs);

    await prefs.clearToken();

    expect(prefs.token, isNull);
    expect(keyring, isEmpty);
    final next = await start();
    expect(next.token, isNull);
    expect(next.serverUrl, server);
    expect(next.login, 'anna');
  });

  test('the token is not in the plain file', () async {
    await signIn(await start());

    expect(await plainFile(), hasLength(5));
    expect('${await plainFile()}', isNot(contains(_token)));
  });

  test('test_no_keyring_keeps_token_in_memory_only', () async {
    FlutterSecureStoragePlatform.instance = _NoKeyring();
    final prefs = await start();

    await signIn(prefs);

    expect(prefs.token, _token);
    expect('${await plainFile()}', isNot(contains(_token)));
    final next = await start();
    expect(next.token, isNull);
    expect(next.login, 'anna');

    await prefs.clearToken();
    expect(prefs.token, isNull);
  });

  test('a token is not used for another user', () async {
    await signIn(await start());

    // The keyring refuses the token of the next user.
    final working = FlutterSecureStoragePlatform.instance;
    FlutterSecureStoragePlatform.instance = _NoKeyring();
    await signIn(await start(), login: 'boris');
    FlutterSecureStoragePlatform.instance = working;

    final prefs = await start();
    expect(prefs.login, 'boris');
    expect(prefs.token, isNull);
  });

  test('a token is not used for another server', () async {
    await signIn(await start());
    FlutterSecureStoragePlatform.instance = _NoKeyring();
    await (await start()).saveSession(
      serverUrl: ServerUrl.parse('https://evil.example'),
      userId: '3f2504e0-4f89-41d3-9a0c-0305e82c3301',
      login: 'anna',
      token: 'other',
    );
    FlutterSecureStoragePlatform.instance = TestFlutterSecureStoragePlatform(
      keyring,
    );

    final prefs = await start();
    expect(prefs.serverUrl, ServerUrl.parse('https://evil.example'));
    expect(prefs.token, isNull);
  });

  test('an old token is not used when the keyring refuses the new one or the '
      'deletion', () async {
    final working = FlutterSecureStoragePlatform.instance;

    for (final change in <Future<void> Function(SessionPrefs)>[
      (prefs) => prefs.saveSession(
        serverUrl: server,
        userId: '3f2504e0-4f89-41d3-9a0c-0305e82c3301',
        login: 'anna',
        token: 'new',
      ),
      (prefs) => prefs.clearToken(),
    ]) {
      await signIn(await start());
      final prefs = await start();
      expect(prefs.token, _token);

      FlutterSecureStoragePlatform.instance = _NoKeyring();
      await change(prefs);
      FlutterSecureStoragePlatform.instance = working;

      expect((await start()).token, isNull);
    }
  });

  test('the old token is deleted before the new one is written', () async {
    await signIn(await start());
    FlutterSecureStoragePlatform.instance = _FullKeyring(keyring);

    await signIn(await start());

    expect(keyring, isEmpty);
  });

  test('a device id that cannot be read is created again', () async {
    await SharedPreferencesAsyncPlatform.instance!.setString(
      'deviceId',
      'phone',
      const SharedPreferencesOptions(),
    );

    final first = await start();

    expect(first.deviceId.value, hasLength(36));
    expect((await start()).deviceId, first.deviceId);
  });
}

/// Refuses only a new entry.
class _FullKeyring extends TestFlutterSecureStoragePlatform {
  _FullKeyring(super.data);

  @override
  Future<void> write({
    required String key,
    required String value,
    required Map<String, String> options,
  }) async => throw PlatformException(code: 'StorageError');
}

/// What the plugin does on Linux without a secret service.
class _NoKeyring extends TestFlutterSecureStoragePlatform {
  _NoKeyring() : super({});

  Never _refuse() => throw PlatformException(code: 'Libsecret error');

  @override
  Future<String?> read({
    required String key,
    required Map<String, String> options,
  }) async => _refuse();

  @override
  Future<void> write({
    required String key,
    required String value,
    required Map<String, String> options,
  }) async => _refuse();

  @override
  Future<void> delete({
    required String key,
    required Map<String, String> options,
  }) async => _refuse();
}
