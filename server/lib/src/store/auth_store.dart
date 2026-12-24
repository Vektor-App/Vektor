import 'dart:typed_data';

import 'package:postgres/postgres.dart';
import 'package:vektor_core/vektor_core.dart';

import '../ids.dart';
import 'db.dart';
import 'user_lock.dart' as user_lock;

enum EndReason {
  logout('logout'),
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
  bool isEnded,
  EndReason? endReason,
});

typedef EndedSession = ({SessionId id, DeviceId? deviceId});

/// Users and sessions. They are found by login or token, before a user is
/// known, so the queries are not scoped to one.
class AuthStore {
  AuthStore(this._db);

  final Db _db;

  Future<T> transaction<T>(Future<T> Function(AuthTx tx) run) =>
      _db.transaction((tx) => run(AuthTx._(tx)));
}

class AuthTx {
  AuthTx._(this._tx);

  final Tx _tx;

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

    return result.affectedRows == 1;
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
  }) => _tx.execute(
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

  Future<StoredSession?> sessionByTokenHash(Uint8List tokenHash) async {
    final rows = await _tx.execute(
      r'''
      SELECT s.id::text, s.user_id::text, s.device_id::text,
        s.temporary, u.temp_password_expires_at,
        s.ended_at IS NOT NULL, s.end_reason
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
      endReason: EndReason.values
          .where((reason) => reason.dbName == row[6])
          .firstOrNull,
    );
  }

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

  /// Returns null if the session has already ended, or if its temporary password
  /// should have expired but was replaced.
  Future<EndedSession?> endSession(
    SessionId id,
    EndReason reason, {
    required DateTime at,
  }) async {
    final rows = await _tx.execute(
      r'''
      UPDATE sessions SET ended_at = $2, end_reason = $3
      WHERE id = $1::uuid AND ended_at IS NULL
        AND (temporary OR $3 <> 'temp_expired')
      RETURNING id::text, device_id::text
      ''',
      parameters: [id.value, at, reason.dbName],
    );

    return rows.map(_ended).firstOrNull;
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
      UPDATE sessions SET ended_at = $2, end_reason = $3
      WHERE user_id = $1::uuid AND ended_at IS NULL
        AND id IS DISTINCT FROM $4::uuid
      RETURNING id::text, device_id::text
      ''',
      parameters: [userId.value, at, reason.dbName, except?.value],
    );

    return rows.map(_ended).toList();
  }

  Future<void> insertEvent({
    required DateTime at,
    required String kind,
    required String login,
    UserId? userId,
    SessionId? sessionId,
    EndReason? endReason,
    DeviceId? deviceId,
  }) => _tx.execute(
    r'''
    INSERT INTO auth_events
      (at, kind, login, user_id, session_id, end_reason, device_id)
    VALUES ($1, $2, $3, $4::uuid, $5::uuid, $6, $7::uuid)
    ''',
    parameters: [
      at,
      kind,
      login,
      userId?.value,
      sessionId?.value,
      endReason?.dbName,
      deviceId?.value,
    ],
  );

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

  EndedSession _ended(ResultRow row) =>
      (id: SessionId(row[0]! as String), deviceId: _deviceId(row[1]));

  DeviceId? _deviceId(Object? value) =>
      value is String ? DeviceId.parse(value) : null;
}
