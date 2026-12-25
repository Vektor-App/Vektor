import 'package:vektor_core/vektor_core.dart' show CurrencyRole;

import 'change_log.dart';
import 'scoped_db.dart';

typedef Device = ({String id, String name});

/// The one that sends the command.
Future<Device> findDevice(ScopedDb db) async {
  final rows = await db.query(
    r'''
    SELECT device_id::text, device_name FROM sessions
    WHERE user_id = $1::uuid AND id = $2::uuid
    ''',
    [db.userId.value, db.sessionId!.value],
  );
  final row = rows.single;

  return (id: row[0]! as String, name: row[1]! as String);
}

/// Null if the user does not read [package] on this device. The account is null
/// if the app is not bound to one.
Future<({String id, ({String id, CurrencyRole role})? account})?> findSource(
  ScopedDb db,
  Device device,
  String package,
) async {
  final rows = await db.query(
    r'''
    SELECT n.id::text, a.id::text, a.currency_role FROM notification_sources n
    LEFT JOIN accounts a ON a.user_id = n.user_id AND a.id = n.account_id
    WHERE n.user_id = $1::uuid AND n.device_id = $2::uuid AND n.package = $3
    ''',
    [db.userId.value, device.id, package],
  );
  if (rows.isEmpty) return null;

  final [id, account, role] = rows.single;

  return (
    id: id! as String,
    account: account == null
        ? null
        : (
            id: account as String,
            role: CurrencyRole.values.byName(role! as String),
          ),
  );
}

/// A new notification came, posted [at]: the hidden warning can come again.
Future<void> touchSource(ScopedDb db, String id, {required DateTime at}) async {
  await db.query(
    r'''
    UPDATE notification_sources SET warning_hidden = false,
      last_notification_at = greatest(last_notification_at, $3)
    WHERE user_id = $1::uuid AND id = $2::uuid
    ''',
    [db.userId.value, id, at],
  );
  await db.record(Entity.notificationSources, id, ChangeOp.upsert);
}

/// Adds the app or changes the one of this device. [newId] is for a new one.
Future<void> saveSource(
  ScopedDb db, {
  required String newId,
  required Device device,
  required String package,
  required String appLabel,
  required String? templateId,
  required String? accountId,
  required int silenceDays,
  required bool isWarningHidden,
  required DateTime at,
}) async {
  final rows = await db.query(
    r'''
    INSERT INTO notification_sources (user_id, id, device_id, device_name,
      package, app_label, template_id, account_id, chosen_at, silence_days,
      warning_hidden)
    VALUES ($1::uuid, $2::uuid, $3::uuid, $4, $5, $6, $7::uuid, $8::uuid, $9,
      $10, $11)
    ON CONFLICT (user_id, device_id, package) DO UPDATE
      SET device_name = excluded.device_name, app_label = excluded.app_label,
        template_id = excluded.template_id, account_id = excluded.account_id,
        silence_days = excluded.silence_days,
        warning_hidden = excluded.warning_hidden
    RETURNING id::text
    ''',
    [
      db.userId.value,
      newId,
      device.id,
      device.name,
      package,
      appLabel,
      templateId,
      accountId,
      at,
      silenceDays,
      isWarningHidden,
    ],
  );
  await db.record(
    Entity.notificationSources,
    rows.single.single! as String,
    ChangeOp.upsert,
  );
}

/// False if the user does not read [package] on this device.
Future<bool> deleteSource(ScopedDb db, Device device, String package) async {
  final rows = await db.query(
    r'''
    DELETE FROM notification_sources
    WHERE user_id = $1::uuid AND device_id = $2::uuid AND package = $3
    RETURNING id::text
    ''',
    [db.userId.value, device.id, package],
  );
  if (rows.isEmpty) return false;

  await db.record(
    Entity.notificationSources,
    rows.single.single! as String,
    ChangeOp.delete,
  );

  return true;
}

/// Before the account or the template is gone: the apps stay chosen without it.
Future<void> unbindSources(
  ScopedDb db, {
  String? accountId,
  String? templateId,
}) async {
  final rows = await db.query(
    r'''
    UPDATE notification_sources
    SET account_id = nullif(account_id, $2::uuid),
      template_id = nullif(template_id, $3::uuid)
    WHERE user_id = $1::uuid
      AND (account_id = $2::uuid OR template_id = $3::uuid)
    RETURNING id::text
    ''',
    [db.userId.value, accountId, templateId],
  );

  for (final row in rows) {
    await db.record(
      Entity.notificationSources,
      row.single! as String,
      ChangeOp.upsert,
    );
  }
}
