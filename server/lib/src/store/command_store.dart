import 'package:postgres/postgres.dart';
import 'package:vektor_core/vektor_core.dart';

import '../ids.dart';
import 'db.dart';
import 'pair_store.dart';
import 'rev_notifier.dart';
import 'scoped_db.dart';

class CommandStore {
  CommandStore(this._db, this._revs);

  final Db _db;
  final RevNotifier _revs;

  /// Runs [run] under the lock of the user and, after the commit, reports the
  /// new revs. With a [partner], whose data changes too, under both locks.
  Future<T> transaction<T>(
    UserId userId,
    Future<T> Function(ScopedDb db) run, {
    Future<OtherUser?> Function(ScopedDb db)? partner,
    SessionId? sessionId,
    required String? ip,
  }) async {
    ScopedDb scope(Tx tx) => ScopedDb(tx, userId, sessionId: sessionId, ip: ip);
    final (result, revs) = await _db.transactionOf(
      userId,
      (tx) async {
        final db = scope(tx);

        return (await run(db), db.revs);
      },
      isCommand: true,
      others: partner == null
          ? null
          : (tx) async => [?(await partner(scope(tx)))?.id],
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
  }) => _db.transactionOf(userId, isCommand: true, (tx) async {
    final result = await run(
      ScopedDb(tx, userId, sessionId: sessionId, ip: ip),
    );
    await tx.rollback();

    return result;
  });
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
