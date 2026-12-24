import '../ids.dart';
import 'scoped_db.dart';

Future<bool> isSessionOpen(ScopedDb db, SessionId id) async {
  final rows = await db.query(
    r'''
    SELECT 1 FROM sessions
    WHERE user_id = $1::uuid AND id = $2::uuid AND ended_at IS NULL
    ''',
    [db.userId.value, id.value],
  );

  return rows.isNotEmpty;
}
