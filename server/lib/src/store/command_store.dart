import 'dart:async';

import 'package:postgres/postgres.dart';
import 'package:vektor_core/vektor_core.dart';

import '../ids.dart';
import 'db.dart';
import 'rev_notifier.dart';
import 'scoped_db.dart';
import 'user_lock.dart';

class CommandStore {
  CommandStore(this._db, this._revs);

  final Db _db;
  final RevNotifier _revs;
  final Map<UserId, Future<void>> _lastTurns = {};

  /// Runs [run] under the lock of the user and, after the commit, reports the
  /// new revs.
  Future<T> transaction<T>(
    UserId userId,
    Future<T> Function(ScopedDb db) run, {
    SessionId? sessionId,
    required String? ip,
  }) async {
    final (result, revs) = await _inTurn(
      userId,
      () => _db.transaction((tx) async {
        await lockUser(tx, userId);
        final db = ScopedDb(tx, userId, sessionId: sessionId, ip: ip);

        return (await run(db), db.revs);
      }),
    );
    revs.forEach(_revs.bump);

    return result;
  }

  /// The same, but nothing of it stays.
  Future<T> trial<T>(
    UserId userId,
    Future<T> Function(ScopedDb db) run, {
    SessionId? sessionId,
    required String? ip,
  }) => _inTurn(
    userId,
    () => _db.transaction((tx) async {
      await lockUser(tx, userId);
      final result = await run(
        ScopedDb(tx, userId, sessionId: sessionId, ip: ip),
      );
      await tx.rollback();

      return result;
    }),
  );

  /// One at a time for a user, without a connection for the ones that wait: the
  /// lock would keep one for each.
  Future<T> _inTurn<T>(UserId userId, Future<T> Function() run) async {
    final before = _lastTurns[userId];
    final turn = Completer<void>();
    _lastTurns[userId] = turn.future;

    try {
      await before;

      return await run();
    } finally {
      turn.complete();
      if (_lastTurns[userId] == turn.future) _lastTurns.remove(userId);
    }
  }
}

/// The answer of a command that was applied before.
Future<CommandResult?> findAppliedCommand(ScopedDb db, CommandId id) async {
  final rows = await db.query(
    r'''
    SELECT rev, result FROM applied_commands
    WHERE user_id = $1::uuid AND command_id = $2::uuid
    ''',
    [db.userId.value, id.value],
  );
  final row = rows.firstOrNull;

  return row == null ? null : CommandResult(row[0]! as int, row[1]);
}

/// Stores [result] as the answer of the command, with the current rev.
Future<CommandResult> insertAppliedCommand(
  ScopedDb db,
  CommandId id,
  SessionId sessionId,
  Object? result, {
  required DateTime at,
}) async {
  final rows = await db.query(
    r'''
    INSERT INTO applied_commands
      (user_id, command_id, session_id, rev, result, applied_at)
    SELECT id, $2::uuid, $3::uuid, rev, $4, $5 FROM users WHERE id = $1::uuid
    RETURNING rev
    ''',
    [
      db.userId.value,
      id.value,
      sessionId.value,
      TypedValue(Type.jsonb, result),
      at,
    ],
  );

  return CommandResult(rows.single.single! as int, result);
}
