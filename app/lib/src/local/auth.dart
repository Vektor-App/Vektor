import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:vektor_core/vektor_core.dart';
import 'package:vektor_sync/vektor_sync.dart';

import 'device.dart';
import 'local_db.dart';
import 'server_url.dart';
import 'session_prefs.dart';
import 'sign_out.dart';

/// What a signed-in user has open.
class Session {
  Session._(
    this.db,
    this.api,
    this._clock,
    this._random, {
    required this.deviceId,
    required this.engine,
    required this.signOut,
  });

  final LocalDb db;
  final ApiClient api;
  final Clock _clock;
  final RandomSource _random;
  final DeviceId deviceId;
  final SyncEngine engine;
  final SignOut signOut;

  /// The devices with an open session, this one first.
  late final Stream<List<Device>> devices = db
      .watchRows(db.sessions, DeviceSession.fromJson)
      .map((rows) => Device.fromSessions(rows, current: deviceId));

  DateTime now() => _clock.now().toLocal();

  /// Ends a session of this user, also one that has already ended.
  Future<void> endSession(String sessionId) async {
    try {
      await engine.submit(
        TerminateSession(CommandId.random(_random), sessionId: sessionId),
      );
    } on DomainError catch (error) {
      if (error.code != DomainErrorCode.notFound) rethrow;
    }
  }

  /// New passwords of changes whose answer was lost: one of them may already be
  /// the password.
  final _unconfirmedPasswords = <String>{};
}

/// Which screen the app shows as a whole.
sealed class AuthState {
  const AuthState();
}

/// The preferences or the database could not be opened, or the database has
/// failed. Nothing is deleted.
class StartFailed extends AuthState {
  const StartFailed(this.error, {required this.canSignOut});

  final Object error;

  /// It is known whose data it is.
  final bool canSignOut;
}

class SignedOut extends AuthState {
  const SignedOut({required this.serverUrl, required this.login});

  /// Of the last sign-in.
  final ServerUrl? serverUrl;
  final String? login;
}

/// The session was started with a temporary password.
class PasswordChangeNeeded extends AuthState {
  const PasswordChangeNeeded(this.session, {this.temporaryPassword});

  final Session session;

  /// Null after a restart: it is only in memory.
  final String? temporaryPassword;
}

class SignedIn extends AuthState {
  const SignedIn(this.session);

  final Session session;
}

/// The session is being closed. Nothing uses its data any more.
class SigningOut extends AuthState {
  const SigningOut(this._signOut);

  final SignOut _signOut;
}

/// Some data is still on the device after a sign-out.
class WipeFailed extends AuthState {
  const WipeFailed(this._signOut);

  final SignOut _signOut;
}

/// Who is signed in. Opens, syncs and closes the data of one user at a time.
class Auth {
  Auth(this._http, this._clock, this._random);

  final http.Client _http;
  final Clock _clock;
  final RandomSource _random;

  /// Null until they could be opened.
  SessionPrefs? _prefs;

  AuthState get state => _state;
  late AuthState _state;

  Stream<AuthState> get states => _states.stream;
  final _states = StreamController<AuthState>.broadcast();

  /// At the start of the app, and again after [StartFailed]. A second call joins
  /// the first.
  Future<void> open() =>
      _opening ??= _open().whenComplete(() => _opening = null);
  Future<void>? _opening;

  Future<void> _open() async {
    try {
      final prefs = _prefs ??= await SessionPrefs.open(_random);

      if (prefs.token == null) {
        _set(_signedOut(prefs));
      } else {
        _signedIn(await _openSession(prefs));
      }
    } on Object catch (error) {
      _fail(error);
    }
  }

  /// Throws the [DomainError] of a refusal. A browser that keeps no data leads
  /// to [StartFailed] before the password is sent.
  Future<void> signIn({
    required ServerUrl serverUrl,
    required String login,
    required String password,
    required String deviceName,
  }) async {
    final prefs = _prefs!;
    final LoginResult result;

    try {
      await LocalDb.checkStorage();
    } on Object catch (error) {
      _fail(error);
      return;
    }

    try {
      result = await ApiClient(serverUrl.uri, _http).login(
        LoginRequest(
          login: login,
          password: password,
          deviceId: prefs.deviceId,
          deviceName: deviceName,
        ),
      );
    } on ServerUnavailable {
      await _tryTo(() => prefs.saveSignIn(serverUrl: serverUrl, login: login));
      rethrow;
    }

    try {
      await prefs.saveSession(
        serverUrl: serverUrl,
        login: result.user.login,
        token: result.token,
      );
      final session = await _openSession(prefs);

      if (result.mustChangePassword) {
        _set(PasswordChangeNeeded(session, temporaryPassword: password));
      } else {
        _signedIn(session);
      }
    } on Object catch (error) {
      _fail(error);
    }
  }

  /// Throws the [DomainError] of a refusal.
  Future<void> changePassword(String current, String next) async {
    final session = _openedSession!;

    try {
      await _changePassword(session, current, next);
    } on SessionTerminated {
      await _terminated(session);
      rethrow;
    } on SessionExpired {
      await _expired(session);
      rethrow;
    }

    if (_state case PasswordChangeNeeded(session: final current)
        when current == session) {
      _signedIn(session);
    }
  }

  /// Throws [UnsentRecords] when there are any and their loss is not
  /// [confirmedUnsent]. After [WipeFailed] it goes on with the deletion.
  Future<void> signOut({required bool confirmedUnsent}) async {
    switch (_state) {
      case SignedOut() || SigningOut():
        return;
      case WipeFailed(:final _signOut):
        _set(SigningOut(_signOut));
        await _close(_signOut, _signOut.wipeAfterTermination);
      case SignedIn(:final session) || PasswordChangeNeeded(:final session):
        await _runSignOut(session.signOut, confirmedUnsent: confirmedUnsent);
      case StartFailed():
        await _runSignOut(
          _signOutOfUnopened(_prefs!),
          confirmedUnsent: confirmedUnsent,
        );
    }
  }

  /// The app is not visible any more. A record that is being sent still gets its
  /// answer.
  void pause() {
    if (_state case SignedIn(:final session)) unawaited(session.engine.stop());
  }

  void resume() {
    if (_state case SignedIn(:final session)) _startSync(session);
  }

  Session? get _openedSession => switch (_state) {
    SignedIn(:final session) || PasswordChangeNeeded(:final session) => session,
    _ => null,
  };

  Future<Session> _openSession(SessionPrefs prefs) async {
    final db = await LocalDb.open(prefs.serverUrl!, prefs.login!, _clock);
    final api = _apiOf(prefs);
    late final Session session;
    final engine = SyncEngine(
      api: api,
      store: db,
      clock: _clock,
      onWipe: () => _terminated(session),
      onError: _log,
    );

    return session = Session._(
      db,
      api,
      _clock,
      _random,
      deviceId: prefs.deviceId,
      engine: engine,
      signOut: SignOut(
        prefs: prefs,
        api: api,
        engine: engine,
        countUnsent: db.countUnsent,
        wipe: db.wipe,
      ),
    );
  }

  SignOut _signOutOfUnopened(SessionPrefs prefs) => SignOut(
    prefs: prefs,
    api: _apiOf(prefs),
    countUnsent: () async => null,
    wipe: () => LocalDb.deleteUnopened(prefs.serverUrl!, prefs.login!),
  );

  ApiClient _apiOf(SessionPrefs prefs) =>
      ApiClient(prefs.serverUrl!.uri, _http, token: prefs.token);

  void _signedIn(Session session) {
    _set(SignedIn(session));
    _startSync(session);
  }

  void _startSync(Session session) {
    unawaited(session.engine.flush().then((_) {}, onError: _log));
    unawaited(_sync(session));
  }

  Future<void> _sync(Session session) async {
    try {
      await session.engine.run();
    } on SessionExpired {
      await _expired(session);
    } on Object catch (error) {
      if (_openedSession != session) return;

      if (error case DomainError(
        code: DomainErrorCode.passwordChangeRequired,
      )) {
        _set(PasswordChangeNeeded(session));
        return;
      }

      // The database has failed, for example the disk is full.
      _fail(error);
      await _tryTo(session.engine.stop);
      await _tryTo(session.db.close);
    }
  }

  Future<void> _changePassword(
    Session session,
    String current,
    String next,
  ) async {
    final unconfirmed = session._unconfirmedPasswords;
    final others = [...unconfirmed];
    var password = current;

    while (true) {
      try {
        await session.api.changePassword(password, next);
        unconfirmed.clear();
        return;
      } on ServerUnavailable {
        unconfirmed.add(next);
        rethrow;
      } on DomainError catch (error) {
        if (error.code != DomainErrorCode.wrongPassword) rethrow;

        if (others.isEmpty) {
          unconfirmed.clear();
          rethrow;
        }
      }

      password = others.removeLast();
    }
  }

  /// The session was idle for too long: its data waits for the next sign-in.
  Future<void> _expired(Session session) async {
    if (_openedSession != session) return;

    final prefs = _prefs!;
    _set(SigningOut(session.signOut));
    await _tryTo(session.engine.stop);
    await _tryTo(session.db.close);
    await _tryTo(prefs.clearToken);
    _leave(session.signOut, _signedOut(prefs));
  }

  /// Also called by the engine, when nothing uses the data any more.
  Future<void> _terminated(Session session) {
    if (_openedSession == session) _set(SigningOut(session.signOut));

    return _close(session.signOut, session.signOut.wipeAfterTermination);
  }

  Future<void> _runSignOut(
    SignOut signOut, {
    required bool confirmedUnsent,
  }) async {
    final before = _state;

    try {
      await _close(
        signOut,
        () => signOut.run(
          confirmedUnsent: confirmedUnsent,
          start: () {
            // The session has ended meanwhile.
            if (_state != before) return false;

            _set(SigningOut(signOut));

            return true;
          },
        ),
      );
    } on UnsentRecords {
      if (_state case SigningOut(_signOut: final current)
          when current == signOut) {
        before is SignedIn ? _signedIn(before.session) : _set(before);
      }

      rethrow;
    }
  }

  Future<void> _close(SignOut signOut, Future<void> Function() end) async {
    try {
      await end();
    } on UnsentRecords {
      rethrow;
    } on Object catch (error) {
      _log(error);
      _leave(signOut, WipeFailed(signOut));
      return;
    }

    _leave(signOut, _signedOut(_prefs!));
  }

  /// Nothing, if another call has already left: the next user may be signed in.
  void _leave(SignOut signOut, AuthState next) {
    if (_state case SigningOut(_signOut: final current)
        when current == signOut) {
      _set(next);
    }
  }

  void _fail(Object error) {
    _log(error);
    _set(StartFailed(error, canSignOut: _prefs?.token != null));
  }

  Future<void> _tryTo(Future<void> Function() act) async {
    try {
      await act();
    } on Object catch (error) {
      _log(error);
    }
  }

  void _set(AuthState state) {
    _state = state;
    _states.add(state);
  }
}

SignedOut _signedOut(SessionPrefs prefs) =>
    SignedOut(serverUrl: prefs.serverUrl, login: prefs.login);

/// Only the type: the text of a database error can hold data of the user.
void _log(Object error, [StackTrace? _]) =>
    debugPrint('Error: ${error.runtimeType}');
