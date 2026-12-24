import 'package:vektor_core/vektor_core.dart';

import 'change_log.dart';
import 'scoped_db.dart';

/// Opens the initial period, which has no payout.
Future<void> insertInitialPeriod(
  ScopedDb db, {
  required String id,
  required LocalDate start,
  required LocalDate? nextExpected,
}) async {
  await db.query(
    r'''
    INSERT INTO periods (user_id, id, kind, status, start_date,
      next_expected_date)
    VALUES ($1::uuid, $2::uuid, 'initial', 'open', $3::text::date,
      $4::text::date)
    ''',
    [db.userId.value, id, '$start', nextExpected?.toString()],
  );
  await db.record(Entity.periods, id, ChangeOp.upsert);
}
