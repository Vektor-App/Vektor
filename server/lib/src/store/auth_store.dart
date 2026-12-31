import 'dart:typed_data';

import 'package:postgres/postgres.dart';
import 'package:vektor_core/vektor_core.dart';

import '../ids.dart';
import '../limits.dart';
import 'change_log.dart';
import 'db.dart';
import 'pair_store.dart';
import 'rev_notifier.dart';
import 'user_deletion.dart';
import 'user_lock.dart' as user_lock;

enum EndReason {
  logout('logout'),
  terminated('terminated'),
  passwordChanged('password_changed'),
  reset('reset'),
  idle('idle'),
  tempExpired('temp_expired');

  const EndReason(this.dbName);

  final String dbName;
}

typedef StoredUser = ({
  UserId id,
  String login,
  String passwordHash,

  /// Null for a permanent password.
  DateTime? temporaryUntil,
});

typedef StoredSession = ({
  SessionId id,
  UserId? userId,
  DeviceId? deviceId,

  /// The session was started with a temporary password.
  bool isTemporary,
  DateTime? temporaryUntil,
  DateTime lastSeenAt,

  /// Of the user, null until the setup.
  String? timeZone,
  bool isEnded,
  EndReason? endReason,
});

typedef EndedSession = ({
  SessionId id,
  DeviceId? deviceId,

  /// [EndReason.idle] if the session was idle for too long, whatever ended it:
  /// its device keeps its data (AC-150).
  EndReason reason,
});

/// Users and sessions. They are found by login or token, before a user is
/// known, so the queries are not scoped to one.
class AuthStore {
  AuthStore(this._db, this._revs);

  final Db _db;
  final RevNotifier _revs;

  /// Under the lock of the user [of], if there is one, or also of all who have a
  /// pair with them. Reports the new revs after the commit.
  Future<T> transaction<T>(
    Future<T> Function(AuthTx tx) run, {
    UserId? of,
    bool withPartners = false,
  }) async {
    final revs = <UserId, int>{};
    Future<T> act(Tx tx) => run(AuthTx(tx, revs));
    final result = await (of == null
        ? _db.transaction(act)
        : _db.transactionOf(
            of,
            act,
            isCommand: false,
            others: withPartners ? (tx) => partnersOf(tx, of) : null,
          ));
    revs.forEach(_revs.bump);

    return result;
  }
}

/// Every start or end of a session goes to the change log of its user.
class AuthTx {
  AuthTx(this._tx, this._revs);

  final Tx _tx;

  /// Gets the last rev of each user whose data was changed.
  final Map<UserId, int> _revs;

  /// Only when the user is not known before: it keeps a connection while it
  /// waits, see [Db.transactionOf].
  Future<void> lockUser(UserId id) => user_lock.lockUser(_tx, id);

  Future<StoredUser?> userByLogin(String login) async => _user(
    await _tx.execute(
      r'''
      SELECT id::text, login, password_hash, temp_password_expires_at
      FROM users WHERE login = $1
      ''',
      parameters: [login],
    ),
  );

  Future<StoredUser?> userById(UserId id) async => _user(
    await _tx.execute(
      r'''
      SELECT id::text, login, password_hash, temp_password_expires_at
      FROM users WHERE id = $1::uuid
      ''',
      parameters: [id.value],
    ),
  );

  Future<List<({String login, DateTime? lastSignInAt})>> users() async {
    final rows = await _tx.execute(
      'SELECT login, last_sign_in_at FROM users ORDER BY login',
    );

    return [
      for (final row in rows)
        (login: row[0]! as String, lastSignInAt: row[1] as DateTime?),
    ];
  }

  /// Returns false if the login is taken.
  Future<bool> insertUser({
    required UserId id,
    required String login,
    required String passwordHash,
    required DateTime temporaryUntil,
  }) async {
    final result = await _tx.execute(
      r'''
      INSERT INTO users
        (id, login, password_hash, password_temporary, temp_password_expires_at)
      VALUES ($1::uuid, $2, $3, true, $4)
      ON CONFLICT (login) DO NOTHING
      ''',
      parameters: [id.value, login, passwordHash, temporaryUntil],
    );
    if (result.affectedRows == 0) return false;

    await _record(id, Entity.users, id.value, ChangeOp.upsert);

    return true;
  }

  Future<void> setTemporaryPassword(
    UserId id, {
    required String passwordHash,
    required DateTime temporaryUntil,
  }) => _tx.execute(
    r'''
    UPDATE users SET password_hash = $2, password_temporary = true,
      temp_password_expires_at = $3
    WHERE id = $1::uuid
    ''',
    parameters: [id.value, passwordHash, temporaryUntil],
  );

  /// Returns false if the password is no longer the one that was checked.
  Future<bool> replacePassword(
    UserId id, {
    required String checkedHash,
    required String newHash,
  }) async {
    final result = await _tx.execute(
      r'''
      UPDATE users SET password_hash = $3, password_temporary = false,
        temp_password_expires_at = NULL
      WHERE id = $1::uuid AND password_hash = $2
      ''',
      parameters: [id.value, checkedHash, newHash],
    );

    return result.affectedRows == 1;
  }

  /// Returns false if the password is no longer the one that was checked.
  Future<bool> setLastSignIn(
    UserId id, {
    required String checkedHash,
    required DateTime at,
  }) async {
    final result = await _tx.execute(
      r'''
      UPDATE users SET last_sign_in_at = $3
      WHERE id = $1::uuid AND password_hash = $2
      ''',
      parameters: [id.value, checkedHash, at],
    );

    return result.affectedRows == 1;
  }

  Future<void> insertSession({
    required SessionId id,
    required Uint8List tokenHash,
    required UserId userId,
    required DeviceId deviceId,
    required String deviceName,
    required bool isTemporary,
    required DateTime at,
  }) async {
    await _tx.execute(
      r'''
      INSERT INTO sessions (id, token_hash, user_id, device_id, device_name,
        temporary, created_at, last_seen_at)
      VALUES ($1::uuid, $2, $3::uuid, $4::uuid, $5, $6, $7, $7)
      ''',
      parameters: [
        id.value,
        TypedValue(Type.byteArray, tokenHash),
        userId.value,
        deviceId.value,
        deviceName,
        isTemporary,
        at,
      ],
    );
    await _record(userId, Entity.sessions, id.value, ChangeOp.upsert);
  }

  Future<StoredSession?> sessionByTokenHash(Uint8List tokenHash) async {
    final rows = await _tx.execute(
      r'''
      SELECT s.id::text, s.user_id::text, s.device_id::text,
        s.temporary, u.temp_password_expires_at,
        s.ended_at IS NOT NULL, s.end_reason, s.last_seen_at, u.time_zone
      FROM sessions s LEFT JOIN users u ON u.id = s.user_id
      WHERE s.token_hash = $1
      ''',
      parameters: [TypedValue(Type.byteArray, tokenHash)],
    );
    final row = rows.firstOrNull;
    if (row == null) return null;

    return (
      id: SessionId(row[0]! as String),
      userId: switch (row[1]) {
        final String id => UserId(id),
        _ => null,
      },
      deviceId: _deviceId(row[2]),
      isTemporary: row[3]! as bool,
      temporaryUntil: row[4] as DateTime?,
      isEnded: row[5]! as bool,
      endReason: _endReason(row[6]),
      lastSeenAt: row[7]! as DateTime,
      timeZone: row[8] as String?,
    );
  }

  Future<bool> isSessionOpen(UserId userId, SessionId id) async {
    final rows = await _tx.execute(
      r'''
      SELECT 1 FROM sessions
      WHERE user_id = $1::uuid AND id = $2::uuid AND ended_at IS NULL
      ''',
      parameters: [userId.value, id.value],
    );

    return rows.isNotEmpty;
  }

  /// Another day of use, for the list of devices. Does nothing if another request
  /// has moved it from [before], or if the session has ended.
  Future<void> setLastSeenDay(
    UserId userId,
    SessionId id,
    DateTime at, {
    required DateTime before,
  }) async {
    final result = await _tx.execute(
      r'''
      UPDATE sessions SET last_seen_at = $2
      WHERE id = $1::uuid AND last_seen_at = $3 AND ended_at IS NULL
      ''',
      parameters: [id.value, at, before],
    );

    if (result.affectedRows == 1) {
      await _record(userId, Entity.sessions, id.value, ChangeOp.upsert);
    }
  }

  /// Without a new rev: the other devices do not need it at once.
  Future<void> setLastSeen(SessionId id, DateTime at) => _tx.execute(
    r'UPDATE sessions SET last_seen_at = $2 WHERE id = $1::uuid',
    parameters: [id.value, at],
  );

  /// Deletes the sessions that ended by [until]. Idle ones stay: their devices
  /// must learn the reason at any time.
  Future<void> purgeEndedSessions(DateTime until) => _tx.execute(
    r"DELETE FROM sessions WHERE ended_at <= $1 AND end_reason <> 'idle'",
    parameters: [until],
  );

  /// The session stays after its temporary password was replaced. Returns false
  /// if it has already ended.
  Future<bool> makeSessionPermanent(SessionId id) async {
    final result = await _tx.execute(
      r'''
      UPDATE sessions SET temporary = false
      WHERE id = $1::uuid AND ended_at IS NULL
      ''',
      parameters: [id.value],
    );

    return result.affectedRows == 1;
  }

  /// Returns null if the session has already ended, if its temporary password
  /// should have expired but was replaced, or if it should be idle but was used.
  Future<EndedSession?> endSession(
    UserId userId,
    SessionId id,
    EndReason reason, {
    required DateTime at,
  }) async {
    final rows = await _tx.execute(
      r'''
      UPDATE sessions SET ended_at = $2, end_reason =
        CASE WHEN last_seen_at <= $4 AND $3 <> 'temp_expired'
          THEN 'idle' ELSE $3 END
      WHERE id = $1::uuid AND user_id = $5::uuid AND ended_at IS NULL
        AND (temporary OR $3 <> 'temp_expired')
        AND (last_seen_at <= $4 OR $3 <> 'idle')
      RETURNING id::text, device_id::text, end_reason
      ''',
      parameters: [
        id.value,
        at,
        reason.dbName,
        at.subtract(sessionIdleTtl),
        userId.value,
      ],
    );

    return (await _recordEnd(userId, rows)).firstOrNull;
  }

  /// Ends the open sessions of the user except [except].
  Future<List<EndedSession>> endSessions(
    UserId userId,
    EndReason reason, {
    required DateTime at,
    SessionId? except,
  }) async {
    final rows = await _tx.execute(
      r'''
      UPDATE sessions SET ended_at = $2, end_reason =
        CASE WHEN last_seen_at <= $5 THEN 'idle' ELSE $3 END
      WHERE user_id = $1::uuid AND ended_at IS NULL
        AND id IS DISTINCT FROM $4::uuid
      RETURNING id::text, device_id::text, end_reason
      ''',
      parameters: [
        userId.value,
        at,
        reason.dbName,
        except?.value,
        at.subtract(sessionIdleTtl),
      ],
    );

    return _recordEnd(userId, rows);
  }

  Future<void> insertEvent({
    required DateTime at,
    required String kind,
    required String? login,
    UserId? userId,
    SessionId? sessionId,
    EndReason? endReason,
    DeviceId? deviceId,
    String? ip,
  }) => _tx.execute(
    r'''
    INSERT INTO auth_events
      (at, kind, login, user_id, session_id, end_reason, device_id, ip)
    VALUES ($1, $2, $3, $4::uuid, $5::uuid, $6, $7::uuid, $8)
    ''',
    parameters: [
      at,
      kind,
      login,
      userId?.value,
      sessionId?.value,
      endReason?.dbName,
      deviceId?.value,
      ip,
    ],
  );

  /// The user cannot be deleted before this transaction ends. Returns false if
  /// that has happened already: then nothing may be written about them. Comes
  /// before every other lock, as in [deleteUser].
  Future<bool> holdUser(UserId id) async {
    final rows = await _tx.execute(
      r'SELECT 1 FROM users WHERE id = $1::uuid FOR KEY SHARE',
      parameters: [id.value],
    );

    return rows.isNotEmpty;
  }

  /// Deletes the user with all of their rows, under their lock. Returns false if
  /// the password is no longer the one that was checked.
  Future<bool> deleteUser(
    UserId id, {
    required String checkedHash,
    required DateTime at,
  }) async {
    // The lock of the row: see [holdUser], which works without the one of the
    // user.
    final rows = await _tx.execute(
      r'''
      SELECT rev FROM users WHERE id = $1::uuid AND password_hash = $2
      FOR UPDATE
      ''',
      parameters: [id.value, checkedHash],
    );
    if (rows.isEmpty) return false;

    _revs.addAll(await leavePairs(_tx, id));
    await deleteUserData(_tx, id);
    await _tx.execute(
      r'''
      UPDATE sessions SET ended_at = $2, end_reason = 'user_deleted',
        user_id = NULL, device_id = NULL, device_name = NULL,
        temporary = false, created_at = $2, last_seen_at = $2, rev = 0
      WHERE user_id = $1::uuid
      ''',
      parameters: [id.value, at],
    );
    await _tx.execute(
      r'DELETE FROM users WHERE id = $1::uuid',
      parameters: [id.value],
    );
    // Wakes the devices that wait for changes.
    _revs[id] = (rows.single.single! as int) + 1;

    return true;
  }

  /// The end of the lock and whether [markLockLogged] has marked it, null if the
  /// login is not locked.
  Future<({DateTime until, bool isLogged})?> lockOf(
    Uint8List loginHash, {
    required DateTime at,
  }) async {
    final rows = await _tx.execute(
      'SELECT locked_until, lock_logged FROM login_throttle '
      r'WHERE login_hash = $1',
      parameters: [TypedValue(Type.byteArray, loginHash)],
    );

    return switch (rows.firstOrNull) {
      [final DateTime until, final bool isLogged] when at.isBefore(until) => (
        until: until,
        isLogged: isLogged,
      ),
      _ => null,
    };
  }

  /// Returns true once for each lock.
  Future<bool> markLockLogged(Uint8List loginHash) async {
    final result = await _tx.execute(
      r'''
      UPDATE login_throttle SET lock_logged = true
      WHERE login_hash = $1 AND NOT lock_logged
      ''',
      parameters: [TypedValue(Type.byteArray, loginHash)],
    );

    return result.affectedRows == 1;
  }

  /// Counts a wrong password; the last one allowed locks the login. The count
  /// starts again after a lock. Returns false if the login is locked: the
  /// attempt is not counted.
  Future<bool> countFailure(Uint8List loginHash, {required DateTime at}) async {
    final result = await _tx.execute(
      r'''
      INSERT INTO login_throttle AS t
        (login_hash, failed_count, last_failed_at, lock_logged)
      VALUES ($1, 1, $4, false)
      ON CONFLICT (login_hash) DO UPDATE SET
        failed_count =
          CASE WHEN t.locked_until IS NULL THEN t.failed_count + 1 ELSE 1 END,
        locked_until =
          CASE WHEN t.locked_until IS NULL AND t.failed_count + 1 >= $2
            THEN $3::timestamptz END,
        last_failed_at = $4,
        lock_logged = false
      WHERE t.locked_until IS NULL OR t.locked_until <= $4
      ''',
      parameters: [
        TypedValue(Type.byteArray, loginHash),
        maxFailedSignIns,
        at.add(signInLockTtl),
        at,
      ],
    );

    return result.affectedRows == 1;
  }

  /// Starts the count of wrong passwords again. Leaves a lock that has not
  /// ended.
  Future<void> clearFailures(Uint8List loginHash, {required DateTime at}) =>
      _tx.execute(
        r'''
        DELETE FROM login_throttle
        WHERE login_hash = $1
          AND (locked_until IS NULL OR locked_until <= $2)
        ''',
        parameters: [TypedValue(Type.byteArray, loginHash), at],
      );

  Future<void> deleteLock(Uint8List loginHash) => _tx.execute(
    r'DELETE FROM login_throttle WHERE login_hash = $1',
    parameters: [TypedValue(Type.byteArray, loginHash)],
  );

  /// Deletes old rows of the sign-in log, locks that ended long ago and counts
  /// without a lock that have not grown for long.
  Future<void> purge({required DateTime at}) async {
    await _tx.execute(
      r'DELETE FROM auth_events WHERE at < $1',
      parameters: [at.subtract(authEventTtl)],
    );
    await _tx.execute(
      r'''
      DELETE FROM login_throttle
      WHERE locked_until < $1 OR (locked_until IS NULL AND last_failed_at < $2)
      ''',
      parameters: [at.subtract(endedLockTtl), at.subtract(failedSignInTtl)],
    );
  }

  StoredUser? _user(Result rows) {
    final row = rows.firstOrNull;
    if (row == null) return null;

    return (
      id: UserId(row[0]! as String),
      login: row[1]! as String,
      passwordHash: row[2]! as String,
      temporaryUntil: row[3] as DateTime?,
    );
  }

  Future<List<EndedSession>> _recordEnd(UserId userId, Result rows) async {
    final sessions = [
      for (final row in rows)
        (
          id: SessionId(row[0]! as String),
          deviceId: _deviceId(row[1]),
          reason: _endReason(row[2])!,
        ),
    ];

    for (final session in sessions) {
      await _record(userId, Entity.sessions, session.id.value, ChangeOp.delete);
    }

    return sessions;
  }

  Future<void> _record(
    UserId userId,
    Entity entity,
    String id,
    ChangeOp op,
  ) async =>
      _revs.addAll(await ChangeLog.record(_tx, [userId], entity, id, op));

  EndReason? _endReason(Object? value) =>
      EndReason.values.where((reason) => reason.dbName == value).firstOrNull;

  DeviceId? _deviceId(Object? value) =>
      value is String ? DeviceId.parse(value) : null;
}
