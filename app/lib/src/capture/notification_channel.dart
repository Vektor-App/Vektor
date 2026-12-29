import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// A caught notification, as it was.
class RawNotification {
  const RawNotification({
    required this.package,
    required this.key,
    required this.text,
    required this.postedAt,
    required this.isSummary,
  });

  /// The app it is from.
  final String package;

  /// The one of Android: an updated notification keeps it.
  final String key;

  /// The title and the text.
  final String text;

  /// `Notification.when`, UTC.
  final DateTime postedAt;

  /// Of a group. Null: caught before that was written down.
  final bool? isSummary;
}

/// An app that can be chosen.
class AppInfo {
  const AppInfo({required this.package, required this.appLabel});

  final String package;
  final String appLabel;
}

/// When to warn about the silence of an app.
class SilenceItem {
  const SilenceItem({
    required this.package,
    required this.appLabel,
    required this.silenceDays,
    required this.chosenAt,
    required this.warningHidden,
  });

  final String package;
  final String appLabel;
  final int silenceDays;
  final DateTime chosenAt;
  final bool warningHidden;

  Map<String, Object?> toJson() => {
    'package': package,
    'appLabel': appLabel,
    'silenceDays': silenceDays,
    'chosenAt': chosenAt.toUtc().toIso8601String(),
    'warningHidden': warningHidden,
  };
}

class SilenceConfig {
  const SilenceConfig({required this.language, required this.items});

  final String language;
  final List<SilenceItem> items;

  Map<String, Object?> toJson() => {
    'language': language,
    'items': [for (final item in items) item.toJson()],
  };
}

/// Later than any clock. A bank can put any number into `Notification.when`,
/// and not every one is a date.
final _latest = DateTime.utc(9999);

/// What [read] gives now, and again when the user comes back to the app.
Stream<T> atEveryReturn<T>(Future<T> Function() read) =>
    Stream.multi((listener) {
      Future<void> check() async {
        try {
          listener.add(await read());
        } on Object catch (error, stack) {
          listener.addError(error, stack);
        }
      }

      final lifecycle = AppLifecycleListener(onResume: check);
      listener.onCancel = lifecycle.dispose;
      unawaited(check());
    });

/// The bank notifications that Android has caught. Only on Android.
class NotificationChannel {
  static const _channel = MethodChannel('vektor/notifications');

  /// Something is waiting for [drain]. One listener, which gets it also when it
  /// was caught before.
  late final Stream<void> caught = _createCaught().stream;

  /// The access now, and again when the user comes back to the app.
  late final Stream<bool> accessGranted = atEveryReturn(isAccessGranted);

  /// [countShown] now, and again when the user comes back to the app, also from
  /// the list of the notifications.
  late final Stream<Map<String, int>> shownCounts = atEveryReturn(countShown);

  /// Everything that is waiting, the oldest one first. Each one is deleted when
  /// the next one is asked for, so what was being handled when the process died
  /// comes again: use `await for`, and expect repeats.
  Stream<RawNotification> drain() async* {
    int? done;

    while (true) {
      final row = await _channel.invokeMapMethod<String, Object?>('next', done);
      if (row == null) return;

      yield RawNotification(
        package: row['package']! as String,
        key: row['key']! as String,
        text: row['text']! as String,
        postedAt: DateTime.fromMillisecondsSinceEpoch(
          min(row['postedAt']! as int, _latest.millisecondsSinceEpoch),
          isUtc: true,
        ),
        isSummary: row['isSummary'] as bool?,
      );
      done = row['id']! as int;
    }
  }

  Future<bool> isAccessGranted() async =>
      (await _channel.invokeMethod<bool>('isAccessGranted'))!;

  Future<void> openAccessSettings() =>
      _channel.invokeMethod('openAccessSettings');

  /// The page of this app in the settings of the phone.
  Future<void> openAppSettings() => _channel.invokeMethod('openAppSettings');

  /// Every other app with a launcher icon, by name.
  Future<List<AppInfo>> listApps() async => [
    for (final app in (await _channel.invokeListMethod<Map<Object?, Object?>>(
      'listApps',
    ))!)
      AppInfo(
        package: app['package']! as String,
        appLabel: app['appLabel']! as String,
      ),
  ];

  /// How many notifications of each app that is read are on the phone now, by the
  /// package. Empty without the access.
  Future<Map<String, int>> countShown() async =>
      (await _channel.invokeMapMethod<String, int>('countShown'))!;

  /// [listApps] now, and again when the user comes back to the app: a bank can be
  /// installed meanwhile.
  Stream<List<AppInfo>> watchApps() => atEveryReturn(listApps);

  /// One [watchApps] for all.
  late final Stream<List<AppInfo>> installedApps = watchApps();

  /// Nothing else is written down. What has been caught from other packages is
  /// deleted; without any package the capture stops.
  Future<void> setWatchedPackages(List<String> packages) =>
      _channel.invokeMethod('setWatchedPackages', packages);

  /// Deletes what has been caught, whoever it is of. What is still shown does
  /// not come again, unless its app updates it: then it is a new notification
  /// and goes to whoever is signed in and reads that app.
  Future<void> clear() => _channel.invokeMethod('clear');

  /// With the first app the phone asks the user whether this one may show
  /// notifications.
  Future<void> setSilenceConfig(SilenceConfig config) =>
      _channel.invokeMethod('setSilenceConfig', jsonEncode(config.toJson()));

  // Without a handler the engine keeps the last message.
  static StreamController<void> _createCaught() {
    late final StreamController<void> caught;

    return caught = StreamController(
      onListen: () =>
          _channel.setMethodCallHandler((call) async => caught.add(null)),
      onCancel: () => _channel.setMethodCallHandler(null),
    );
  }
}
