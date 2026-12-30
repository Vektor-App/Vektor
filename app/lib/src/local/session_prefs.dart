import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vektor_core/vektor_core.dart';

import 'server_url.dart';

const _serverUrlKey = 'serverUrl';
const _loginKey = 'login';
const _userIdKey = 'userId';
const _deviceIdKey = 'deviceId';
const _sessionIdKey = 'sessionId';
const _tokenKey = 'token';
const _mustChangePasswordKey = 'mustChangePassword';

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
    this._file,
    this._random, {
    required this.deviceId,
    required this._serverUrl,
    required this._login,
    required this._userId,
    required this._token,
    required this._mustChangePassword,
    required this.isTokenUnread,
  });

  /// Reads everything, and creates the [deviceId] at the first start.
  static Future<SessionPrefs> open(RandomSource random) async {
    final file = SharedPreferencesAsync();
    final savedDeviceId = _readDeviceId(await file.getString(_deviceIdKey));
    final deviceId = savedDeviceId ?? DeviceId.random(random);
    if (savedDeviceId == null) {
      await file.setString(_deviceIdKey, deviceId.value);
    }

    final sessionId = await file.getString(_sessionIdKey);
    final token = await _readToken(sessionId);

    return SessionPrefs._(
      file,
      random,
      deviceId: deviceId,
      serverUrl: _readServerUrl(await file.getString(_serverUrlKey)),
      login: await file.getString(_loginKey),
      userId: await file.getString(_userIdKey),
      token: token,
      mustChangePassword: await file.getBool(_mustChangePasswordKey) ?? false,
      isTokenUnread: sessionId != null && token == null,
    );
  }

  final SharedPreferencesAsync _file;
  final RandomSource _random;

  /// Stays the same after a sign-out.
  final DeviceId deviceId;

  ServerUrl? _serverUrl;
  String? _login;
  String? _userId;
  String? _token;
  bool _mustChangePassword;

  /// The server and the login of the last sign-in: the next one starts with them.
  ServerUrl? get serverUrl => _serverUrl;
  String? get login => _login;

  /// Of the last session, null for one of an older version. Another user can have
  /// the same [login] later.
  String? get userId => _userId;

  /// Null when nobody is signed in.
  String? get token => _token;

  /// At the start: there is a session, but the keyring did not give its token.
  /// Another engine of the app can still have it in memory.
  final bool isTokenUnread;

  /// The session was started with a temporary password that is still in use.
  bool get mustChangePassword => _mustChangePassword;

  Future<void> saveSession({
    required ServerUrl serverUrl,
    required String login,
    required String userId,
    required String token,
    bool mustChangePassword = false,
  }) async {
    _serverUrl = serverUrl;
    _login = login;
    _userId = userId;
    _token = token;

    await _forgetSavedToken();
    await _file.setString(_serverUrlKey, '${serverUrl.uri}');
    await _file.setString(_loginKey, login);
    await _file.setString(_userIdKey, userId);
    await _saveMustChangePassword(mustChangePassword);

    final sessionId = _random.uuid();
    await _withKeyring(
      () =>
          _keyring.write(key: _tokenKey, value: jsonEncode([sessionId, token])),
    );
    await _file.setString(_sessionIdKey, sessionId);
  }

  Future<void> savePasswordChangeNeeded() => _saveMustChangePassword(true);

  Future<void> savePasswordChanged() => _saveMustChangePassword(false);

  Future<void> _saveMustChangePassword(bool value) async {
    _mustChangePassword = value;

    if (value) {
      await _file.setBool(_mustChangePasswordKey, true);
    } else {
      await _file.remove(_mustChangePasswordKey);
    }
  }

  /// Keeps what was typed for the next attempt. Nobody is signed in then.
  Future<void> saveSignIn({
    required ServerUrl serverUrl,
    required String login,
  }) async {
    // First: a token never goes to another server.
    await clearToken();
    _serverUrl = serverUrl;
    _login = login;
    await _file.setString(_serverUrlKey, '${serverUrl.uri}');
    await _file.setString(_loginKey, login);
  }

  /// After the user was deleted: nobody signs in with the login again.
  Future<void> forgetLogin() async {
    _login = null;
    _userId = null;
    await _file.remove(_loginKey);
    await _file.remove(_userIdKey);
  }

  Future<void> clearToken() async {
    _token = null;
    await _forgetSavedToken();
  }

  /// The keyring can refuse to delete the token. Without the id of its session
  /// in the plain file it is not used any more, so the id goes first.
  Future<void> _forgetSavedToken() async {
    await _file.remove(_sessionIdKey);
    await _withKeyring(() => _keyring.delete(key: _tokenKey));
  }

  static DeviceId? _readDeviceId(String? text) {
    if (text == null) return null;

    try {
      return DeviceId.parse(text);
    } on FormatException {
      return null;
    }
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

  /// The token is saved with the id of its session, so an old one that the
  /// keyring has kept is not used with the server and login of a new session.
  static Future<String?> _readToken(String? sessionId) async {
    if (sessionId == null) return null;

    return _withKeyring(() async {
      final saved = await _keyring.read(key: _tokenKey);
      if (saved == null) return null;

      final [savedSessionId, token] = (jsonDecode(saved) as List)
          .cast<String>();

      return savedSessionId == sessionId ? token : null;
    });
  }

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
