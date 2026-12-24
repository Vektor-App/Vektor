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

/// The date of the payout that will close the period, null without a schedule.
Future<void> setNextExpected(
  ScopedDb db,
  String periodId,
  LocalDate? date,
) async {
  await db.query(
    r'''
    UPDATE periods SET next_expected_date = $3::text::date
    WHERE user_id = $1::uuid AND id = $2::uuid
    ''',
    [db.userId.value, periodId, date?.toString()],
  );
  await db.record(Entity.periods, periodId, ChangeOp.upsert);
}
