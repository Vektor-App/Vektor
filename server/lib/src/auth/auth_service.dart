import 'package:vektor_core/vektor_core.dart';

import '../ids.dart';
import '../limits.dart';
import '../store/auth_store.dart';
import 'auth_context.dart';
import 'auth_log.dart';
import 'password_hasher.dart';
import 'password_policy.dart';
import 'secrets.dart';

final _login = RegExp(r'^[^\s\p{C}]+$', unicode: true);

/// Every start or end of a session runs under the lock of its user. Passwords
/// are hashed outside of transactions, so a change of the password checks that
/// the hash is still the one that was verified.
class AuthService {
  AuthService(this._store, this._hasher, this._clock, this._random)
    : _log = AuthLog(_clock);

  final AuthStore _store;
  final PasswordHasher _hasher;
  final Clock _clock;
  final RandomSource _random;
  final AuthLog _log;

  /// Returns the session and its token, which is not stored.
  Future<(Session, String)> login(
    String login,
    String password,
    DeviceId deviceId,
    String deviceName,
  ) async {
    final user = await _store.transaction((tx) => tx.userByLogin(login));

    Future<void> log(AuthEvent event) => _store.transaction(
      (tx) => _log.write(
        tx,
        event,
        login: login,
        userId: user?.id,
        deviceId: deviceId,
      ),
    );

    final bool isCorrect;

    try {
      isCorrect = await _verify(
        password,
        user?.passwordHash ?? PasswordHasher.dummyHash,
      );
    } on DomainError {
      await log(AuthEvent.loginBusy);
      rethrow;
    }

    if (user == null || !isCorrect) {
      await log(AuthEvent.loginFailed);
      throw const DomainError(DomainErrorCode.wrongCredentials);
    }

    if (_hasExpired(user.temporaryUntil)) {
      await log(AuthEvent.loginFailed);
      throw const DomainError(DomainErrorCode.temporaryPasswordExpired);
    }

    final token = generateToken(_random);
    final session = Session(
      id: SessionId(_random.uuid()),
      userId: user.id,
      login: user.login,
      mustChangePassword: user.temporaryUntil != null,
    );

    final hasStarted = await _store.transaction((tx) async {
      await tx.lockUser(user.id);
      final now = _clock.now();
      final isCurrent = await tx.setLastSignIn(
        user.id,
        checkedHash: user.passwordHash,
        at: now,
      );
      if (!isCurrent) return false;

      await tx.insertSession(
        id: session.id,
        tokenHash: hashToken(token),
        userId: user.id,
        deviceId: deviceId,
        deviceName: deviceName,
        isTemporary: session.mustChangePassword,
        at: now,
      );
      await _log.write(
        tx,
        AuthEvent.loginOk,
        login: login,
        userId: user.id,
        sessionId: session.id,
        deviceId: deviceId,
      );

      return true;
    });

    if (!hasStarted) {
      await log(AuthEvent.loginFailed);
      throw const DomainError(DomainErrorCode.wrongCredentials);
    }

    return (session, token);
  }

  /// Throws [SessionExpired] or [SessionTerminated].
  Future<AuthContext> authenticate(String token) async {
    final session = await _store.transaction(
      (tx) => tx.sessionByTokenHash(hashToken(token)),
    );
    final userId = session?.userId;

    if (session?.endReason == EndReason.idle) throw const SessionExpired();
    if (session == null || userId == null || session.isEnded) {
      throw const SessionTerminated();
    }

    if (session.isTemporary && _hasExpired(session.temporaryUntil)) {
      final hasEnded = await _end(userId, session.id, EndReason.tempExpired);
      if (hasEnded) throw const SessionTerminated();

      // Another request has just ended the session or replaced the password.
      return authenticate(token);
    }

    final now = _clock.now();
    final idle = now.difference(session.lastSeenAt);

    if (idle >= sessionIdleTtl) {
      final hasEnded = await _end(userId, session.id, EndReason.idle);
      if (hasEnded) throw const SessionExpired();

      // Another request has just ended or used the session.
      return authenticate(token);
    }

    if (idle >= lastSeenInterval) {
      await _store.transaction((tx) => tx.setLastSeen(session.id, now));
    }

    return AuthContext(
      userId: userId,
      sessionId: session.id,
      mustChangePassword: session.isTemporary,
    );
  }

  Future<void> changePassword(
    AuthContext ctx,
    String current,
    String next,
  ) async {
    const wrongPassword = DomainError(DomainErrorCode.wrongPassword);
    final user = await _store.transaction((tx) => tx.userById(ctx.userId));

    if (user == null) throw const SessionTerminated();
    if (!await _verify(current, user.passwordHash)) throw wrongPassword;

    PasswordPolicy.check(
      next,
      login: user.login,
      temporaryPassword: user.temporaryUntil == null ? null : current,
    );
    final newHash = await _hasher.hash(next);

    await _store.transaction((tx) async {
      await tx.lockUser(user.id);
      final isOpen = await tx.makeSessionPermanent(ctx.sessionId);
      if (!isOpen) throw const SessionTerminated();

      final isReplaced = await tx.replacePassword(
        user.id,
        checkedHash: user.passwordHash,
        newHash: newHash,
      );
      if (!isReplaced) throw wrongPassword;

      await _log.write(
        tx,
        AuthEvent.passwordChanged,
        login: user.login,
        userId: user.id,
        sessionId: ctx.sessionId,
      );
      await _endAll(tx, user, EndReason.passwordChanged, ctx.sessionId);
    });
  }

  Future<void> logout(AuthContext ctx) async {
    final hasEnded = await _end(ctx.userId, ctx.sessionId, EndReason.logout);
    if (!hasEnded) throw const SessionTerminated();
  }

  /// Returns the temporary password. Throws [LoginAlreadyExists], or
  /// `invalidPayload` for a login that is empty, too long or has spaces.
  Future<String> createUser(String login) async {
    if (login.length > maxNameLength || !_login.hasMatch(login)) {
      throw DomainError.invalidPayload('login');
    }

    final password = generateTemporaryPassword(_random);
    final hash = await _hasher.hash(password);
    final id = UserId(_random.uuid());

    await _store.transaction((tx) async {
      final isInserted = await tx.insertUser(
        id: id,
        login: login,
        passwordHash: hash,
        temporaryUntil: _clock.now().add(temporaryPasswordTtl),
      );
      if (!isInserted) throw const LoginAlreadyExists();

      await _log.write(tx, AuthEvent.userCreated, login: login, userId: id);
    });

    return password;
  }

  /// Returns the new temporary password. Throws `userNotFound`.
  Future<String> resetPassword(String login) async {
    final password = generateTemporaryPassword(_random);
    final hash = await _hasher.hash(password);

    await _store.transaction((tx) async {
      final user = await tx.userByLogin(login);
      if (user == null) throw const DomainError(DomainErrorCode.userNotFound);

      await tx.lockUser(user.id);
      await tx.setTemporaryPassword(
        user.id,
        passwordHash: hash,
        temporaryUntil: _clock.now().add(temporaryPasswordTtl),
      );
      await _log.write(
        tx,
        AuthEvent.passwordReset,
        login: login,
        userId: user.id,
      );
      await _endAll(tx, user, EndReason.reset, null);
    });

    return password;
  }

  Future<List<({String login, DateTime? lastSignInAt})>> listUsers() =>
      _store.transaction((tx) => tx.users());

  /// Deletes the sessions that ended long ago: an unknown token gets the same
  /// answer as theirs.
  Future<void> purgeEndedSessions() => _store.transaction(
    (tx) => tx.purgeEndedSessions(_clock.now().subtract(endedSessionTtl)),
  );

  bool _hasExpired(DateTime? until) =>
      until != null && !_clock.now().isBefore(until);

  /// A password that is too long is wrong and takes no time of the hasher.
  Future<bool> _verify(String password, String hash) async =>
      PasswordPolicy.isWithinMaxLength(password) &&
      await _hasher.verify(password, hash);

  /// Returns false if the session was not there to end.
  Future<bool> _end(UserId userId, SessionId sessionId, EndReason reason) =>
      _store.transaction((tx) async {
        await tx.lockUser(userId);
        final user = await tx.userById(userId);
        final session = await tx.endSession(
          userId,
          sessionId,
          reason,
          at: _clock.now(),
        );
        if (user == null || session == null) return false;

        await _logEnd(tx, user, session);

        return true;
      });

  Future<void> _endAll(
    AuthTx tx,
    StoredUser user,
    EndReason reason,
    SessionId? except,
  ) async {
    final sessions = await tx.endSessions(
      user.id,
      reason,
      at: _clock.now(),
      except: except,
    );

    for (final session in sessions) {
      await _logEnd(tx, user, session);
    }
  }

  Future<void> _logEnd(AuthTx tx, StoredUser user, EndedSession session) =>
      _log.write(
        tx,
        AuthEvent.sessionEnded,
        login: user.login,
        userId: user.id,
        sessionId: session.id,
        endReason: session.reason,
        deviceId: session.deviceId,
      );
}
