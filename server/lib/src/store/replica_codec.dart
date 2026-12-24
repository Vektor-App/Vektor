import 'change_log.dart';

/// The only columns that leave the server.
abstract final class ReplicaCodec {
  static Map<String, Object?> encode(Entity entity, Map<String, Object?> row) =>
      {for (final column in _columns(entity)) column: _json(row[column])};

  static List<String> _columns(Entity entity) => switch (entity) {
    Entity.users => const [
      'login',
      'language',
      'primary_currency',
      'second_currency',
      'time_zone',
      'threshold_primary',
      'threshold_second',
      'modules',
      'setup_step',
    ],
    Entity.sessions => const [
      'id',
      'device_id',
      'device_name',
      'created_at',
      'last_seen_at',
    ],
  };

  static Object? _json(Object? value) =>
      value is DateTime ? value.toIso8601String() : value;
}
