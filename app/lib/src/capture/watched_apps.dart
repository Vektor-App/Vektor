import 'dart:async';
import 'dart:convert';

import 'package:flutter/widgets.dart';

import '../../l10n/app_localizations.dart';
import '../local/auth.dart';
import '../local/capture_control.dart';
import '../local/settings.dart';
import '../local/template_row.dart';
import 'notification_channel.dart';

/// Tells Android which apps the user who is signed in reads on this device, and
/// when to warn about their silence (UC-12). In the engine of the UI.
class WatchedApps {
  WatchedApps(this._channel, {this._capture});

  final NotificationChannel _channel;
  final CaptureControl? _capture;

  /// Null: nobody's apps are read.
  Session? _session;
  var _following = const <StreamSubscription<void>>[];
  Settings? _settings;
  List<NotificationSource>? _sources;

  /// What was given to Android last.
  String? _sent;

  /// One after the other, in the order of the changes.
  Future<void> _working = Future.value();

  /// At the start of the app, and at every change of the [state].
  void follow(AuthState state) {
    _stop();

    if (state case SignedIn(:final session)) {
      _session = session;
      _following = [
        session.data.settings.listen((settings) {
          _settings = settings;
          _update();
        }),
        session.data.notificationSources.listen((sources) {
          _sources = sources;
          _update();
        }),
        // Without a source the first sync changes none of them.
        session.engine.status.listen((_) => _update()),
      ];
    } else if (state is SignedOut) {
      // The app can have been closed before its data was deleted.
      forget().ignore();
    }
  }

  /// Nothing is read any more, and what was caught is deleted. The apps come
  /// back with the next [SignedIn]. Before the data of a user is deleted: the
  /// capture would open it again.
  Future<void> forget() {
    _stop();

    return _do(() async {
      await forgetApps(_channel);
      _capture?.stopped();
    });
  }

  void _stop() {
    for (final subscription in _following) {
      unawaited(subscription.cancel());
    }
    _following = const [];
    _session = null;
    _settings = null;
    _sources = null;
    _sent = null;
  }

  void _update() {
    final session = _session;
    final (settings, sources) = (_settings, _sources);
    // A list that is not loaded yet looks like an empty one.
    if (session == null ||
        settings == null ||
        sources == null ||
        !session.data.isLoaded) {
      return;
    }

    final config = SilenceConfig(
      language: settings.language?.name ?? _languageOfDevice,
      items: [
        for (final source in sources)
          if (source.deviceId == session.deviceId.value)
            SilenceItem(
              package: source.package,
              appLabel: source.appLabel,
              silenceDays: source.silenceDays,
              chosenAt: source.chosenAt,
              warningHidden: source.warningHidden,
            ),
      ],
    );
    final next = jsonEncode(config.toJson());
    if (next == _sent) return;

    _sent = next;
    _do(() async {
      if (_session != session) return;

      await _channel.setWatchedPackages([
        for (final item in config.items) item.package,
      ]);
      if (config.items.isEmpty) _capture?.stopped();
      await _channel.setSilenceConfig(config);
    }).onError((error, _) {
      // The next change or sync tries again.
      if (_session == session) _sent = null;
      debugPrint('Error: ${error.runtimeType}');
    });
  }

  Future<void> _do(Future<void> Function() act) {
    final done = _working.then((_) => act());
    _working = done.then((_) {}, onError: (_) {});

    return done;
  }
}

/// The one that the app takes too.
String get _languageOfDevice => basicLocaleListResolution(
  WidgetsBinding.instance.platformDispatcher.locales,
  AppLocalizations.supportedLocales,
).languageCode;

/// For the end of a session: nothing is read, and nothing caught is left. The
/// engine of the capture stops, so there it has to be the last thing.
Future<void> forgetApps(NotificationChannel channel) async {
  await channel.clear();
  await channel.setSilenceConfig(
    const SilenceConfig(language: 'en', items: []),
  );
  await channel.setWatchedPackages([]);
}
