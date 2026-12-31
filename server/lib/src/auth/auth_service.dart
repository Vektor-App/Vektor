import 'package:vektor_core/vektor_core.dart';

import '../engine/time_zone.dart';
import '../ids.dart';
import '../limits.dart';
import '../store/auth_store.dart';
import 'auth_context.dart';
import 'auth_log.dart';
import 'password_hasher.dart';
import 'password_policy.dart';
import 'secrets.dart';

final _login = RegExp(r'^[^\s\p{C}]+$', unicode: true);

const _wrongPassword = DomainError(DomainErrorCode.wrongPassword);
const _wrongCredentials = DomainError(DomainErrorCode.wrongCredentials);

/// Writes an event of the current request.
typedef _Write = Future<void> Function(AuthTx tx, AuthEvent event);

/// Every start or end of a session runs under the lock of its user. Passwords
/// are hashed outside of transactions, so a change of the password checks that
/// the hash is still the one that was verified.
///
/// Wrong passwords are counted per login, whether it exists or not. A lock is
/// checked before a password is verified and again with its result: of parallel
/// attempts, those over the limit do not learn whether they were right.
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
    String deviceName, {
    required String? ip,
  }) async {
    final user = await _store.transaction((tx) => tx.userByLogin(login));

    Future<void> log(AuthTx tx, AuthEvent event) => _log.write(
      tx,
      event,
      login: user?.login,
      userId: user?.id,
      deviceId: deviceId,
      ip: ip,
    );
    Future<DomainError> countFailure(AuthTx tx) =>
        _countFailure(tx, login, _wrongCredentials, AuthEvent.loginFailed, log);
    // Deleted after they were found. Until then the deletion waits.
    Future<bool> isGone(AuthTx tx) async =>
        user != null && !await tx.holdUser(user.id);

    final lock = await _store.transaction(
      (tx) => _lockError(tx, login, log, isGone: isGone),
    );
    if (lock != null) throw lock;

    final isCorrect = await _verify(
      password,
      user?.passwordHash ?? PasswordHasher.dummyHash,
    );

    if (user == null || !isCorrect) {
      throw await _store.transaction(
        (tx) async =>
            await isGone(tx) ? _wrongCredentials : await countFailure(tx),
      );
    }

    final token = generateToken(_random);
    final session = Session(
      id: SessionId(_random.uuid()),
      userId: user.id,
      login: user.login,
      mustChangePassword: user.temporaryUntil != null,
    );

    final error = await _store.transaction(of: user.id, (tx) async {
      if (await isGone(tx)) return _wrongCredentials;

      if (_hasExpired(user.temporaryUntil)) {
        final lock = await _lockError(tx, login, log);
        if (lock != null) return lock;

        await log(tx, AuthEvent.loginFailed);

        return const DomainError(DomainErrorCode.temporaryPasswordExpired);
      }

      final lock = await _clearFailures(tx, login, log);
      if (lock != null) return lock;

      final now = _clock.now();
      final isCurrent = await tx.setLastSignIn(
        user.id,
        checkedHash: user.passwordHash,
        at: now,
      );
      if (!isCurrent) return countFailure(tx);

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
        ip: ip,
      );

      return null;
    });

    if (error != null) throw error;

    return (session, token);
  }

  /// Throws [SessionExpired] or [SessionTerminated].
  Future<AuthContext> authenticate(String token, {required String? ip}) async {
    final session = await _store.transaction(
      (tx) => tx.sessionByTokenHash(hashToken(token)),
    );
    final userId = session?.userId;

    if (session?.endReason == EndReason.idle) throw const SessionExpired();
    if (session == null || userId == null || session.isEnded) {
      throw const SessionTerminated();
    }

    if (session.isTemporary && _hasExpired(session.temporaryUntil)) {
      final hasEnded = await _end(
        userId,
        session.id,
        EndReason.tempExpired,
        ip,
      );
      if (hasEnded) throw const SessionTerminated();

      // Another request has just ended the session or replaced the password.
      return authenticate(token, ip: ip);
    }

    final now = _clock.now();
    final idle = now.difference(session.lastSeenAt);

    if (idle >= sessionIdleTtl) {
      final hasEnded = await _end(userId, session.id, EndReason.idle, ip);
      if (hasEnded) throw const SessionExpired();

      // Another request has just ended or used the session.
      return authenticate(token, ip: ip);
    }

    if (idle >= lastSeenInterval) {
      final zone = TimeZone(session.timeZone ?? 'UTC');
      final before = session.lastSeenAt;
      final isSameDay = zone.dateOf(now) == zone.dateOf(before);

      await _store.transaction(
        of: isSameDay ? null : userId,
        (tx) => isSameDay
            ? tx.setLastSeen(session.id, now)
            : tx.setLastSeenDay(userId, session.id, now, before: before),
      );
    }

    return AuthContext(
      userId: userId,
      sessionId: session.id,
      mustChangePassword: session.isTemporary,
      ip: ip,
    );
  }

  Future<void> changePassword(
    AuthContext ctx,
    String current,
    String next,
  ) async {
    final user = await _checkPassword(ctx, current);

    PasswordPolicy.check(
      next,
      login: user.login,
      temporaryPassword: user.temporaryUntil == null ? null : current,
    );
    final newHash = await _hasher.hash(next);

    await _store.transaction(of: user.id, (tx) async {
      final isOpen = await tx.makeSessionPermanent(ctx.sessionId);
      if (!isOpen) throw const SessionTerminated();

      final isReplaced = await tx.replacePassword(
        user.id,
        checkedHash: user.passwordHash,
        newHash: newHash,
      );
      if (!isReplaced) throw _wrongPassword;

      await _logOf(ctx, user)(tx, AuthEvent.passwordChanged);
      await _endAll(
        tx,
        user,
        EndReason.passwordChanged,
        except: ctx.sessionId,
        ip: ctx.ip,
      );
    });
  }

  /// Deletes the user with everything that belongs to them. Of the sessions only
  /// the hash of the token stays, so their devices learn that they have ended.
  Future<void> deleteMe(AuthContext ctx, String password) async {
    final user = await _checkPassword(ctx, password);

    await _store.transaction(of: user.id, withPartners: true, (tx) async {
      if (!await tx.isSessionOpen(user.id, ctx.sessionId)) {
        throw const SessionTerminated();
      }

      final isDeleted = await tx.deleteUser(
        user.id,
        checkedHash: user.passwordHash,
        at: _clock.now(),
      );
      if (!isDeleted) throw _wrongPassword;

      await tx.deleteLock(hashLogin(user.login));
    });
  }

  /// Counts a wrong [password] like one at the sign-in.
  Future<StoredUser> _checkPassword(AuthContext ctx, String password) async {
    final user = await _store.transaction((tx) => tx.userById(ctx.userId));
    if (user == null) throw const SessionTerminated();

    final log = _logOf(ctx, user);
    final lock = await _store.transaction(
      (tx) async => await tx.holdUser(user.id)
          ? await _lockError(tx, user.login, log)
          : const SessionTerminated(),
    );
    if (lock != null) throw lock;

    final isCorrect = await _verify(password, user.passwordHash);
    final error = await _store.transaction((tx) async {
      // A password replaced on another device has ended this session: then the
      // old one is not a wrong attempt.
      if (!await tx.holdUser(user.id) ||
          !await tx.isSessionOpen(user.id, ctx.sessionId)) {
        return const SessionTerminated();
      }

      return isCorrect
          ? _clearFailures(tx, user.login, log)
          : _countFailure(
              tx,
              user.login,
              _wrongPassword,
              AuthEvent.passwordFailed,
              log,
            );
    });
    if (error != null) throw error;

    return user;
  }

  _Write _logOf(AuthContext ctx, StoredUser user) =>
      (tx, event) => _log.write(
        tx,
        event,
        login: user.login,
        userId: user.id,
        sessionId: ctx.sessionId,
        ip: ctx.ip,
      );

  Future<void> logout(AuthContext ctx) async {
    final hasEnded = await _end(
      ctx.userId,
      ctx.sessionId,
      EndReason.logout,
      ctx.ip,
    );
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

      // Of the attempts before the user existed.
      await tx.deleteLock(hashLogin(login));
      await _log.write(tx, AuthEvent.userCreated, login: login, userId: id);
    });

    return password;
  }

  /// Returns the new temporary password, which works at once: a lock of the
  /// login ends. Throws `userNotFound`.
  Future<String> resetPassword(String login) async {
    final password = generateTemporaryPassword(_random);
    final hash = await _hasher.hash(password);

    await _store.transaction((tx) async {
      final user = await tx.userByLogin(login);
      if (user == null) throw const DomainError(DomainErrorCode.userNotFound);

      await tx.lockUser(user.id);
      if (!await tx.holdUser(user.id)) {
        throw const DomainError(DomainErrorCode.userNotFound);
      }

      await tx.setTemporaryPassword(
        user.id,
        passwordHash: hash,
        temporaryUntil: _clock.now().add(temporaryPasswordTtl),
      );
      await tx.deleteLock(hashLogin(login));
      await _log.write(
        tx,
        AuthEvent.passwordReset,
        login: login,
        userId: user.id,
      );
      await _endAll(tx, user, EndReason.reset);
    });

    return password;
  }

  Future<List<({String login, DateTime? lastSignInAt})>> listUsers() =>
      _store.transaction((tx) => tx.users());

  /// Deletes every row of sign-ins that is kept for a limited time. A session
  /// that ended long ago is not missed: an unknown token gets the same answer.
  Future<void> purge() => _store.transaction((tx) async {
    final now = _clock.now();
    await tx.purge(at: now);
    await tx.purgeEndedSessions(now.subtract(endedSessionTtl));
  });

  /// `loginLocked` while the login is locked. Only the first refusal of a lock
  /// is logged, so repeated requests do not fill the sign-in log.
  ///
  /// [isGone] is asked only before a write: a lock of the row would take longer
  /// for a login that exists. If it is true, nothing is written and the answer is
  /// `wrongCredentials`.
  Future<DomainError?> _lockError(
    AuthTx tx,
    String login,
    _Write log, {
    Future<bool> Function(AuthTx tx)? isGone,
  }) async {
    final hash = hashLogin(login);
    final lock = await tx.lockOf(hash, at: _clock.now());
    if (lock == null) return null;

    if (!lock.isLogged) {
      if (isGone != null && await isGone(tx)) return _wrongCredentials;

      if (await tx.markLockLogged(hash)) await log(tx, AuthEvent.loginLocked);
    }

    return DomainError(DomainErrorCode.loginLocked, {
      'until': lock.until.toIso8601String(),
    });
  }

  /// Returns [wrong], or `loginLocked` if the attempt was over the limit.
  Future<DomainError> _countFailure(
    AuthTx tx,
    String login,
    DomainError wrong,
    AuthEvent event,
    _Write log,
  ) async {
    final isCounted = await tx.countFailure(hashLogin(login), at: _clock.now());
    if (!isCounted) return await _lockError(tx, login, log) ?? wrong;

    await log(tx, event);

    return wrong;
  }

  /// After a correct password. Returns `loginLocked` if the login was locked
  /// meanwhile.
  Future<DomainError?> _clearFailures(
    AuthTx tx,
    String login,
    _Write log,
  ) async {
    await tx.clearFailures(hashLogin(login), at: _clock.now());

    return _lockError(tx, login, log);
  }

  bool _hasExpired(DateTime? until) =>
      until != null && !_clock.now().isBefore(until);

  /// A password that is too long is wrong and takes no time of the hasher.
  Future<bool> _verify(String password, String hash) async =>
      PasswordPolicy.isWithinMaxLength(password) &&
      await _hasher.verify(password, hash);

  /// Returns false if the session was not there to end.
  Future<bool> _end(
    UserId userId,
    SessionId sessionId,
    EndReason reason,
    String? ip,
  ) => _store.transaction(of: userId, (tx) async {
    final user = await tx.userById(userId);
    final session = await tx.endSession(
      userId,
      sessionId,
      reason,
      at: _clock.now(),
    );
    if (user == null || session == null) return false;

    await _logEnd(tx, user, session, ip);

    return true;
  });

  Future<void> _endAll(
    AuthTx tx,
    StoredUser user,
    EndReason reason, {
    SessionId? except,
    String? ip,
  }) async {
    final sessions = await tx.endSessions(
      user.id,
      reason,
      at: _clock.now(),
      except: except,
    );

    for (final session in sessions) {
      await _logEnd(tx, user, session, ip);
    }
  }

  Future<void> _logEnd(
    AuthTx tx,
    StoredUser user,
    EndedSession session,
    String? ip,
  ) => _log.write(
    tx,
    AuthEvent.sessionEnded,
    login: user.login,
    userId: user.id,
    sessionId: session.id,
    endReason: session.reason,
    deviceId: session.deviceId,
    ip: ip,
  );
}
