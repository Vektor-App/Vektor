import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:vektor_core/vektor_core.dart';
import 'package:vektor_sync/vektor_sync.dart';

import 'capture_control.dart';
import 'device.dart';
import 'local_db.dart';
import 'server_url.dart';
import 'session_prefs.dart';
import 'sign_out.dart';
import 'user_data.dart';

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

  late final data = UserData(db, engine, _clock, _random, device: deviceId);

  DateTime now() => _clock.now().toLocal();

  /// Throws [ConnectionNeeded] when it is known that nothing can be sent.
  Future<void> checkOnline() async {
    if (!await engine.checkOnline()) throw const ConnectionNeeded();
  }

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

  /// How the server has ended it, once that is known.
  _End? _end;

  /// The user is being deleted from this device.
  var _isDeleting = false;

  /// The server has confirmed it.
  var _isDeleted = false;
}

enum _End { expired, terminated }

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
  const SignedOut({
    required this.serverUrl,
    required this.login,
    this.isTokenUnread = false,
    this.isDeleted = false,
  });

  /// Of the last sign-in. A login that was deleted from here is not kept.
  final ServerUrl? serverUrl;
  final String? login;

  /// Somebody can be signed in, but this engine cannot know it.
  final bool isTokenUnread;

  /// The user was just deleted from this device.
  final bool isDeleted;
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

/// A sign-out has found a new record after it had begun. Nothing is deleted, and
/// nothing is sent until the user has decided.
class SignOutStopped extends AuthState {
  const SignOutStopped(this.count, this._before);

  /// Of the unsent records, null if it is not known.
  final int? count;
  final AuthState _before;

  /// Still open, null when its data could not be opened.
  Session? get session => _sessionOf(_before);
}

/// The session is being closed. Nothing uses its data any more. Only the call
/// that has set this state leaves it.
class SigningOut extends AuthState {
  const SigningOut({this.isDeleting = false});

  /// The user has deleted the account.
  final bool isDeleting;
}

/// Some data is still on the device after a sign-out.
class WipeFailed extends AuthState {
  const WipeFailed(this._signOut, [this._session]);

  final SignOut _signOut;
  final Session? _session;
}

/// Who is signed in. Opens, syncs and closes the data of one user at a time.
class Auth {
  Auth(
    this._http,
    this._clock,
    this._random,
    this._deleteFiles, {
    this._capture,
    this._clearCaught,
  });

  final http.Client _http;
  final Clock _clock;
  final RandomSource _random;

  /// Of the user, outside of the database.
  final Future<void> Function() _deleteFiles;

  /// Null where nothing else uses the session.
  final CaptureControl? _capture;

  /// Deletes the notifications that nobody has taken yet: it is not known of
  /// which user they are. Null where nothing is caught.
  final Future<void> Function()? _clearCaught;

  /// Null until they could be opened.
  SessionPrefs? _prefs;

  AuthState get state => _state!;

  /// Null before the first [open] has completed.
  AuthState? _state;

  Stream<AuthState> get states => _states.stream;
  final _states = StreamController<AuthState>.broadcast();

  /// At the start of the app, and again after [StartFailed]. A second call joins
  /// the first.
  Future<void> open() async {
    if (_state case null || StartFailed()) {
      await (_opening ??= _open().whenComplete(() => _opening = null));
    }
  }

  Future<void>? _opening;

  Future<void> _open() async {
    try {
      final prefs = _prefs ??= await SessionPrefs.open(_random);

      if (!_hasSession(prefs)) {
        _set(
          SignedOut(
            serverUrl: prefs.serverUrl,
            login: prefs.login,
            isTokenUnread: prefs.isTokenUnread,
          ),
        );
        return;
      }

      final session = await _openSession(prefs);

      if (prefs.mustChangePassword) {
        _set(PasswordChangeNeeded(session));
        unawaited(_askPasswordChange(session));
      } else {
        _signedIn(session);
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
      // A capture that has found nobody signed in ends first: it empties the
      // list of the apps.
      await _capture?.pause();
      // Caught while nobody was signed in, or of the user before.
      await _clearCaught?.call();
      await prefs.saveSession(
        serverUrl: serverUrl,
        login: result.user.login,
        userId: result.user.id,
        token: result.token,
        mustChangePassword: result.mustChangePassword,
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

    await _finishingEnded(
      session,
      () => session.api.changePassword(current, next),
    );
    await _passwordChanged(session);
  }

  /// Deletes the user on the server and then the data on this device. Throws the
  /// [DomainError] of a refusal.
  Future<void> deleteMe(String password) async {
    final session = _openedSession!;

    await session.checkOnline();
    session._isDeleting = true;

    try {
      await _finishingEnded(session, () => session.api.deleteMe(password));
    } on DomainError {
      session._isDeleting = false;
      rethrow;
    }

    session._isDeleted = true;
    await _ended(session, _End.terminated);

    // The sync has learned it before this answer came.
    if (_state case SignedOut(isDeleted: false)) await _setDeleted();
  }

  /// Closes the [session] when the answer to the request [send] is that it has
  /// ended.
  Future<void> _finishingEnded(
    Session session,
    Future<void> Function() send,
  ) async {
    try {
      await send();
    } on SessionTerminated {
      await _ended(session, _End.terminated);
      rethrow;
    } on SessionExpired {
      await _ended(session, _End.expired);
      rethrow;
    }
  }

  Future<void> _passwordChanged(Session session) async {
    // Not for the next user.
    if (_openedSession != session) return;

    await _tryTo(_prefs!.savePasswordChanged);

    if (_state case PasswordChangeNeeded(session: final current)
        when current == session) {
      _signedIn(session);
    }
  }

  /// The password may have been changed without this device knowing it: the
  /// answer was lost, or came during a sign-out. One request, whose data is not
  /// used, tells it.
  Future<void> _askPasswordChange(Session session) async {
    final now = session.now();

    try {
      await session.api.sync(
        session.db.rev,
        LocalDate(now.year, now.month, now.day),
        Duration.zero,
      );
      await _passwordChanged(session);
    } on SessionTerminated {
      await _ended(session, _End.terminated);
    } on SessionExpired {
      await _ended(session, _End.expired);
    } on DomainError {
      // It still has to be changed, or there is no connection.
    }
  }

  /// Throws [UnsentRecords] when there are any and their loss is not
  /// [confirmedUnsent], or leads to [SignOutStopped] when one was made after the
  /// sign-out had begun. After [WipeFailed] it goes on with the deletion.
  Future<void> signOut({required bool confirmedUnsent}) async {
    // What is being opened is what to sign out of.
    await _opening;

    switch (state) {
      case SignedOut() || SigningOut():
        return;
      case WipeFailed(:final _signOut, :final _session):
        await _wipe(_signOut, _session);
      case SignedIn() || PasswordChangeNeeded() || SignOutStopped():
        final session = _openedSession!;
        await _signOut(
          session.signOut,
          session: session,
          confirmedUnsent: confirmedUnsent,
        );
      case StartFailed(:final canSignOut):
        if (!canSignOut) return;

        await _signOut(
          _signOutOfUnopened(_prefs!),
          confirmedUnsent: confirmedUnsent,
        );
    }
  }

  /// The answer to [SignOutStopped].
  void staySignedIn() {
    if (_state case SignOutStopped(:final _before)) _restore(_before);
  }

  /// The app is not visible any more. A record that is being sent still gets its
  /// answer.
  void pause() {
    if (_state case SignedIn(:final session)) {
      session.data.sentAfterLongOffline.value = 0;
      session.data.confirmedPayment.value = null;
      session.data.takenBack.value = null;
      unawaited(session.engine.stop());
    }
  }

  void resume() {
    if (_state case SignedIn(:final session)) _startSync(session);
  }

  /// Leaves the data to the other engine of the app. Nobody is signed out.
  Future<void> close() async {
    await _opening;
    if (_state is SigningOut) {
      await states.firstWhere((state) => state is! SigningOut);
    }

    if (_openedSession case final session?) {
      await _tryTo(session.engine.stop);
      await _tryTo(session.db.close);
    }
  }

  Session? get _openedSession => _sessionOf(_state);

  /// Without what a deleted user with the same login has left.
  Future<LocalDb> _openDb(SessionPrefs prefs) async {
    Future<LocalDb> open() =>
        LocalDb.open(prefs.serverUrl!, prefs.login!, _clock);
    final db = await open();
    final userId = prefs.userId;
    if (userId == null || await db.claim(userId)) return db;

    await _wipeWith(db.wipe);
    final empty = await open();
    await empty.claim(userId);

    return empty;
  }

  Future<Session> _openSession(SessionPrefs prefs) async {
    final db = await _openDb(prefs);
    final api = _apiOf(prefs);
    late final Session session;
    final engine = SyncEngine(
      api: api,
      store: db,
      clock: _clock,
      onWipe: () => _ended(session, _End.terminated),
      onError: _log,
      onFlushed: (report) => session.data.addSent(report),
      onSent: (command, result) => session.data.addResult(command, result),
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
        stop: () => _stop(engine),
        countUnsent: db.countUnsent,
        wipe: () => _wipeWith(db.wipe),
      ),
    );
  }

  SignOut _signOutOfUnopened(SessionPrefs prefs) => SignOut(
    prefs: prefs,
    api: _apiOf(prefs),
    stop: () => _stop(null),
    countUnsent: () async => null,
    wipe: () =>
        _wipeWith(() => LocalDb.deleteUnopened(prefs.serverUrl!, prefs.login!)),
  );

  /// Before a sign-out: neither engine of the app uses the session after it.
  Future<void> _stop(SyncEngine? engine) async {
    await _capture?.pause();
    await engine?.stop();
  }

  Future<void> _wipeWith(Future<void> Function() wipe) async {
    await _deleteFiles();
    await _clearCaught?.call();
    await wipe();
  }

  ApiClient _apiOf(SessionPrefs prefs) =>
      ApiClient(prefs.serverUrl!.uri, _http, token: prefs.token);

  void _signedIn(Session session) {
    _set(SignedIn(session));
    _startSync(session);
  }

  void _startSync(Session session) {
    unawaited(_tryTo(session.data.purgeOriginals));
    unawaited(session.engine.flush().then((_) {}, onError: _log));
    unawaited(_sync(session));
  }

  Future<void> _sync(Session session) async {
    try {
      await session.engine.run();
    } on SessionExpired {
      await _ended(session, _End.expired);
    } on Object catch (error) {
      if (_openedSession != session) return;

      if (error case DomainError(
        code: DomainErrorCode.passwordChangeRequired,
      )) {
        _set(PasswordChangeNeeded(session));
        await _tryTo(_prefs!.savePasswordChangeNeeded);
        return;
      }

      // The database has failed, for example the disk is full.
      _fail(error);
      await _tryTo(session.engine.stop);
      await _tryTo(session.db.close);
    }
  }

  /// The server has ended the session. Does nothing while a sign-out is closing
  /// it: that one finds out by itself.
  Future<void> _ended(Session session, _End end) async {
    session._end = end;
    if (_openedSession == session) await _finish(session, end);
  }

  Future<void> _finish(Session session, _End end) async {
    if (end == _End.terminated) return _wipe(session.signOut, session);

    // It was idle for too long: its data waits for the next sign-in.
    final prefs = _prefs!;
    _set(const SigningOut());
    await _tryTo(() => _stop(session.engine));
    await _tryTo(() async => _clearCaught?.call());
    await _tryTo(session.db.close);
    await _tryTo(prefs.clearToken);
    _set(_signedOut(prefs));
  }

  /// [session] is null when its data cannot be opened.
  Future<void> _wipe(SignOut signOut, Session? session) async {
    _set(SigningOut(isDeleting: session?._isDeleting ?? false));

    try {
      await signOut.wipeAfterTermination();
    } on Object catch (error) {
      _log(error);
      _set(WipeFailed(signOut, session));
      return;
    }

    if (session?._isDeleted ?? false) return _setDeleted();

    _set(_signedOut(_prefs!));
  }

  Future<void> _setDeleted() async {
    await _tryTo(_prefs!.forgetLogin);
    _set(_signedOut(_prefs!, isDeleted: true));
  }

  /// [session] is null when its data cannot be opened.
  Future<void> _signOut(
    SignOut signOut, {
    required bool confirmedUnsent,
    Session? session,
  }) async {
    final before = state;
    var hasBegun = false;

    try {
      await signOut.run(
        confirmedUnsent: confirmedUnsent,
        start: () {
          // Another sign-out or the server was first, and closes the session.
          if (_state != before) return false;

          _set(const SigningOut());

          return hasBegun = true;
        },
      );
    } on UnsentRecords catch (unsent) {
      if (!hasBegun) {
        if (_state != before) return;

        rethrow;
      }

      if (session?._end case final end?) return _finish(session!, end);

      _set(SignOutStopped(unsent.count, before));
      return;
    } on Object catch (error) {
      _log(error);
      _set(WipeFailed(signOut));
      return;
    }

    if (hasBegun) _set(_signedOut(_prefs!));
  }

  void _restore(AuthState before) {
    if (before is SignedIn) return _signedIn(before.session);

    _set(before);
    if (before is PasswordChangeNeeded) {
      unawaited(_askPasswordChange(before.session));
    }
  }

  void _fail(Object error) {
    _log(error);
    _set(StartFailed(error, canSignOut: _hasSession(_prefs)));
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

    if (state is! SigningOut &&
        state is! SignOutStopped &&
        state is! WipeFailed) {
      _capture?.resume();
    }
  }
}

Session? _sessionOf(AuthState? state) => switch (state) {
  SignedIn(:final session) || PasswordChangeNeeded(:final session) => session,
  SignOutStopped(:final _before) => _sessionOf(_before),
  _ => null,
};

/// The address of a debug build is not taken over by a release build.
bool _hasSession(SessionPrefs? prefs) =>
    prefs?.token != null && prefs?.serverUrl != null && prefs?.login != null;

SignedOut _signedOut(SessionPrefs prefs, {bool isDeleted = false}) => SignedOut(
  serverUrl: prefs.serverUrl,
  login: prefs.login,
  isDeleted: isDeleted,
);

/// Only the type: the text of a database error can hold data of the user.
void _log(Object error, [StackTrace? _]) =>
    debugPrint('Error: ${error.runtimeType}');
