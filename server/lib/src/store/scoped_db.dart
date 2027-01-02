import 'package:postgres/postgres.dart';
import 'package:vektor_core/vektor_core.dart';

import '../auth/auth_log.dart';
import '../ids.dart';
import 'auth_store.dart';
import 'change_log.dart';
import 'db.dart';

/// A pair of joint payers as one of its members has it. [partner] is null after
/// the deletion of that account. [currency] is that of the ledger.
typedef StoredPair = ({
  String id,
  UserId? partner,
  PairStatus status,
  bool isInviter,
  String currency,
});

/// A transaction in the name of one user (D-17).
class ScopedDb {
  ScopedDb(this._tx, this.userId, {this.sessionId, required this._ip});

  final Tx _tx;
  final UserId userId;

  /// Of the device that sends the command. Null outside of a command.
  final SessionId? sessionId;

  /// The address of the client, for the sign-in log.
  final String? _ip;

  /// The last rev of each user whose data was changed.
  final revs = <UserId, int>{};

  /// Only for the functions of `store/`, which add [userId] themselves.
  Future<Result> query(String sql, [List<Object?> params = const []]) =>
      _tx.execute(sql, parameters: params);

  /// Runs [run]. Nothing of it stays when it throws a [DomainError], which is
  /// returned, or when it is only [isTrial].
  Future<DomainError?> attempt(
    Future<void> Function() run, {
    bool isTrial = false,
  }) async {
    DomainError? error;
    await _tx.execute('SAVEPOINT attempt');

    try {
      await run();
    } on DomainError catch (e) {
      error = e;
    }

    if (error != null || isTrial) {
      await _tx.execute('ROLLBACK TO SAVEPOINT attempt');
    }

    // It stays after a rollback, and one around it has the same name.
    await _tx.execute('RELEASE SAVEPOINT attempt');

    return error;
  }

  Future<bool> isSessionOpen(SessionId id) =>
      AuthTx(_tx, revs).isSessionOpen(userId, id);

  /// Ends an open session of the user and writes it to the sign-in log. Returns
  /// false if there is none.
  Future<bool> endSession(
    SessionId id,
    EndReason reason,
    AuthLog log, {
    required DateTime at,
  }) async {
    final tx = AuthTx(_tx, revs);
    final user = await tx.userById(userId);
    final session = await tx.endSession(userId, id, reason, at: at);
    if (user == null || session == null) return false;

    await log.write(
      tx,
      AuthEvent.sessionEnded,
      login: user.login,
      userId: userId,
      sessionId: id,
      endReason: session.reason,
      deviceId: session.deviceId,
      ip: _ip,
    );

    return true;
  }

  Future<void> record(Entity entity, String id, ChangeOp op) async =>
      revs.addAll(await ChangeLog.record(_tx, [userId], entity, id, op));

  /// The pair, only for one of its two members. For anybody else there is none:
  /// `notFound`. Every command on the rows of a pair starts here.
  Future<StoredPair> requireMember(String pairId) async {
    final rows = await _tx.execute(
      r'''
      SELECT (CASE user_a WHEN $2::uuid THEN user_b ELSE user_a END)::text,
        status, coalesce(invited_by = $2::uuid, false),
        coalesce(
          currency, (SELECT primary_currency FROM users WHERE id = invited_by)
        )
      FROM pairs WHERE id = $1::uuid AND $2::uuid IN (user_a, user_b)
      ''',
      parameters: [pairId, userId.value],
    );
    final row = rows.firstOrNull;
    if (row == null) throw const DomainError(DomainErrorCode.notFound);

    final partner = row[0] as String?;

    return (
      id: pairId,
      partner: partner == null ? null : UserId(partner),
      status: PairStatus.values.byName(row[1]! as String),
      isInviter: row[2]! as bool,
      currency: row[3]! as String,
    );
  }

  /// A change of a row that belongs to a pair, for both members.
  Future<void> recordShared(
    Entity entity,
    String id, {
    required String pairId,
  }) async {
    final pair = await requireMember(pairId);
    revs.addAll(
      await ChangeLog.record(
        _tx,
        [userId, ?pair.partner],
        entity,
        id,
        ChangeOp.upsert,
      ),
    );
  }

  /// See [ChangeLog.recordAll]. Returns the first rev.
  Future<int> recordAll(Entity entity, List<String> ids) async {
    final (first, last) = await ChangeLog.recordAll(_tx, userId, entity, ids);
    revs[userId] = last;

    return first;
  }
}
