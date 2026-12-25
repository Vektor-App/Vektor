import 'dart:async';

import 'src/capture/notification_channel.dart';

export 'src/capture/notification_channel.dart';

/// A phone in memory, with the rules of the Android side.
class FakeNotificationChannel implements NotificationChannel {
  FakeNotificationChannel({this.apps = const []});

  /// By name.
  final List<AppInfo> apps;

  final _inbox = <RawNotification>[];
  final _access = StreamController<bool>.broadcast();
  final _caught = StreamController<void>();
  var _isGranted = false;
  var _watched = const <String>[];
  SilenceConfig? silenceConfig;

  /// How often the user was sent to the settings.
  var openedSettings = 0;

  List<String> get watchedPackages => _watched;

  /// The user changes it in the settings and comes back.
  void setAccess({required bool isGranted}) {
    _isGranted = isGranted;
    _access.add(isGranted);
  }

  /// An app shows it.
  void post(RawNotification notification) {
    final RawNotification(:package, :key, :text, :postedAt) = notification;
    final isRepeated = _inbox.any(
      (other) =>
          other.package == package &&
          other.key == key &&
          other.text == text &&
          other.postedAt == postedAt,
    );
    if (!_isGranted || !_watched.contains(package) || isRepeated) return;

    _inbox.add(notification);
    _caught.add(null);
  }

  @override
  late final Stream<void> caught = _caught.stream;

  @override
  late final Stream<bool> accessGranted = Stream.multi((listener) {
    listener.add(_isGranted);
    final changes = _access.stream.listen(listener.add);
    listener.onCancel = changes.cancel;
  });

  @override
  Stream<RawNotification> drain() async* {
    while (_inbox.isNotEmpty) {
      final notification = _inbox.first;
      yield notification;
      _inbox.remove(notification);
    }
  }

  @override
  Future<bool> isAccessGranted() async => _isGranted;

  @override
  Future<void> openAccessSettings() async => openedSettings++;

  @override
  Future<List<AppInfo>> listApps() async => apps;

  @override
  Future<void> setWatchedPackages(List<String> packages) async {
    _watched = [...packages];
    _inbox.removeWhere((other) => !packages.contains(other.package));
  }

  @override
  Future<void> setSilenceConfig(SilenceConfig config) async =>
      silenceConfig = config;
}
