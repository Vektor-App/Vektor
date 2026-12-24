import '../ids.dart';
import 'db.dart';

enum Entity {
  users(null),
  sessions(r'''
    UPDATE sessions SET rev = $3 WHERE id = $1::uuid AND user_id = $2::uuid
    ''');

  const Entity(this._setRev);

  /// Stores the rev in the row itself. In `users` it is already there.
  final String? _setRev;
}

enum ChangeOp { upsert, delete }

abstract final class ChangeLog {
  /// Gives the change the next rev of each user and replaces the older entry of
  /// the same entity. Returns the new revs. Every change has its own rev, so a
  /// page of changes can end at any of them.
  static Future<Map<UserId, int>> record(
    Tx tx,
    List<UserId> users,
    Entity entity,
    String id,
    ChangeOp op,
  ) async {
    final revs = <UserId, int>{};

    for (final user in users) {
      final rows = await tx.execute(
        r'''
        WITH next AS (
          UPDATE users SET rev = rev + 1 WHERE id = $1::uuid RETURNING id, rev
        )
        INSERT INTO change_log (user_id, rev, entity, entity_id, op)
        SELECT id, rev, $2, $3::uuid, $4 FROM next
        ON CONFLICT (user_id, entity, entity_id)
          DO UPDATE SET rev = excluded.rev, op = excluded.op
        RETURNING rev
        ''',
        parameters: [user.value, entity.name, id, op.name],
      );
      final rev = rows.single.single! as int;
      revs[user] = rev;

      if (entity._setRev case final sql?) {
        await tx.execute(sql, parameters: [id, user.value, rev]);
      }
    }

    return revs;
  }
}
