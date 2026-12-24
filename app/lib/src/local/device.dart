import 'package:vektor_core/vektor_core.dart';

/// A device of the user with all its open sessions.
class Device {
  const Device({
    required this.id,
    required this.name,
    required this.lastSeenAt,
    required this.sessionIds,
  });

  /// One device for each id, [current] first, then the last seen.
  static List<Device> fromSessions(
    Iterable<DeviceSession> sessions, {
    required DeviceId current,
  }) {
    final byDevice = <DeviceId, List<DeviceSession>>{};
    for (final session in sessions) {
      (byDevice[session.deviceId] ??= []).add(session);
    }

    return [
      for (final MapEntry(key: id, value: sessions) in byDevice.entries)
        _of(id, sessions),
    ]..sort((a, b) {
      if (a.id == current) return -1;
      if (b.id == current) return 1;

      return b.lastSeenAt.compareTo(a.lastSeenAt);
    });
  }

  static Device _of(DeviceId id, List<DeviceSession> sessions) {
    final last = sessions.reduce(
      (a, b) => b.lastSeenAt.isAfter(a.lastSeenAt) ? b : a,
    );

    return Device(
      id: id,
      name: last.deviceName,
      lastSeenAt: last.lastSeenAt,
      sessionIds: [for (final session in sessions) session.id],
    );
  }

  final DeviceId id;
  final String name;
  final DateTime lastSeenAt;
  final List<String> sessionIds;
}

/// A row of `sessions` in the replica.
class DeviceSession {
  const DeviceSession({
    required this.id,
    required this.deviceId,
    required this.deviceName,
    required this.lastSeenAt,
  });

  /// Throws a [FormatException] if the row cannot be read.
  factory DeviceSession.fromJson(Map<String, Object?> json) => switch (json) {
    {
      'id': final String id,
      'device_id': final String deviceId,
      'device_name': final String deviceName,
      'last_seen_at': final String lastSeenAt,
    } =>
      DeviceSession(
        id: id,
        deviceId: DeviceId.parse(deviceId),
        deviceName: deviceName,
        lastSeenAt: DateTime.parse(lastSeenAt),
      ),
    _ => throw const FormatException('Not a session'),
  };

  final String id;
  final DeviceId deviceId;
  final String deviceName;
  final DateTime lastSeenAt;
}
