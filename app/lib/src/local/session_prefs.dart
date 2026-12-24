import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vektor_core/vektor_core.dart';

import 'server_url.dart';

const _serverUrlKey = 'serverUrl';
const _loginKey = 'login';
const _deviceIdKey = 'deviceId';
const _sessionKey = 'session';

const _keyring = FlutterSecureStorage(
  // The token is not restored from a backup to another device (T-I9).
  iOptions: IOSOptions(
    accessibility: KeychainAccessibility.unlocked_this_device,
  ),
  // The other Keychain needs a signature of a paid developer account.
  mOptions: MacOsOptions(usesDataProtectionKeychain: false),
);

/// Who is signed in, and which installation this is. The token is only in the
/// secure storage of the system; without one it is in memory for this run. The
/// rest is not secret and is in a plain preferences file.
class SessionPrefs {
  SessionPrefs._(
    this._file, {
    required this.deviceId,
    required this._serverUrl,
    required this._login,
    required this._token,
  });

  /// Reads everything, and creates the [deviceId] at the first start.
  static Future<SessionPrefs> open(RandomSource random) async {
    final file = SharedPreferencesAsync();
    final savedDeviceId = await file.getString(_deviceIdKey);
    final deviceId = savedDeviceId == null
        ? DeviceId.random(random)
        : DeviceId.parse(savedDeviceId);
    if (savedDeviceId == null) {
      await file.setString(_deviceIdKey, deviceId.value);
    }

    final serverUrl = _readServerUrl(await file.getString(_serverUrlKey));
    final login = await file.getString(_loginKey);

    return SessionPrefs._(
      file,
      deviceId: deviceId,
      serverUrl: serverUrl,
      login: login,
      token: await _readToken(serverUrl, login),
    );
  }

  final SharedPreferencesAsync _file;

  /// Stays the same after a sign-out.
  final DeviceId deviceId;

  ServerUrl? _serverUrl;
  String? _login;
  String? _token;

  /// The server and the login of the last sign-in: the next one starts with them.
  ServerUrl? get serverUrl => _serverUrl;
  String? get login => _login;

  /// Null when nobody is signed in.
  String? get token => _token;

  Future<void> saveSession({
    required ServerUrl serverUrl,
    required String login,
    required String token,
  }) async {
    _serverUrl = serverUrl;
    _login = login;
    _token = token;

    await _file.setString(_serverUrlKey, '${serverUrl.uri}');
    await _file.setString(_loginKey, login);
    await _withKeyring(
      () => _keyring.write(
        key: _sessionKey,
        value: jsonEncode(['${serverUrl.uri}', login, token]),
      ),
    );
  }

  Future<void> clearToken() async {
    _token = null;
    await _withKeyring(() => _keyring.delete(key: _sessionKey));
  }

  /// A release build does not take over `http://localhost` of a debug build.
  static ServerUrl? _readServerUrl(String? text) {
    if (text == null) return null;

    try {
      return ServerUrl.parse(text);
    } on ServerUrlError {
      return null;
    }
  }

  /// The token is saved with its server and login. When the keyring has refused
  /// a later write, the old token must not be used with the data of a new user.
  static Future<String?> _readToken(ServerUrl? serverUrl, String? login) =>
      _withKeyring(() async {
        final saved = await _keyring.read(key: _sessionKey);
        if (saved == null) return null;

        final [savedServerUrl, savedLogin, token] = (jsonDecode(saved) as List)
            .cast<String>();

        return savedServerUrl == '${serverUrl?.uri}' && savedLogin == login
            ? token
            : null;
      });

  /// Null when there is no keyring or it refuses: the token is then in memory
  /// only. Each platform has its own errors for it, on the web not even an
  /// [Exception].
  static Future<T?> _withKeyring<T>(Future<T?> Function() use) async {
    try {
      return await use();
    } on Object {
      return null;
    }
  }
}
