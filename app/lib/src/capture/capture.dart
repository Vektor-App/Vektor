import 'dart:async';

import 'package:flutter/foundation.dart';

import '../local/auth.dart';
import '../parse/parse_runner.dart';
import 'capture_port.dart';
import 'notification_channel.dart';
import 'notification_ingest.dart';
import 'watched_apps.dart';

/// Records what is caught, also without the UI. The session is open only while
/// there is something to save or to send, so it is always the one of now.
class Capture {
  Capture({
    required this._openAuth,
    required this._channel,
    required this._parser,
  });

  /// Not opened yet.
  final Auth Function() _openAuth;
  final NotificationChannel _channel;
  final ParseRunner _parser;

  late final CapturePort _port;

  /// Something has come, or the user signs out.
  var _woken = Completer<void>()..complete();

  /// Completes when no session is open.
  Future<void> _working = Future.value();
  var _isClosed = false;

  /// At the start, at every notification, after a sign-out that was stopped, and
  /// once a day for the old texts.
  Future<void> run() async {
    _port = CapturePort(
      onPause: () {
        _wake();

        return _working;
      },
      onResume: _wake,
    );
    final caught = _channel.caught.listen((_) => _wake());
    final daily = Timer.periodic(const Duration(days: 1), (_) => _wake());

    while (!_isClosed) {
      await _woken.future;
      _woken = Completer();
      if (!_isClosed && !_port.isPaused) await (_working = _work());
    }

    daily.cancel();
    await caught.cancel();
    _port.close();
  }

  /// Ends [run]. The engine of Android just goes.
  void close() {
    _isClosed = true;
    _wake();
  }

  void _wake() {
    if (!_woken.isCompleted) _woken.complete();
  }

  /// Never fails: the notifications stay in the inbox until the next time.
  Future<void> _work() async {
    final auth = _openAuth();

    try {
      await auth.open();
      if (auth.state case SignedIn(:final session)) await _drain(auth, session);
    } on Object catch (error) {
      // Only the type: the text can hold data of the user.
      debugPrint('Error: ${error.runtimeType}');
    } finally {
      await auth.close();
    }

    // It can have ended at any moment until now, or before: the process can die
    // between the end of a session and the last step here.
    if (auth.state case SignedOut(isTokenUnread: false)) await _end();
  }

  /// Nobody is signed in. With this Android stops the engine, so nobody has to
  /// wait for it any more.
  Future<void> _end() async {
    _port.hide();

    try {
      await forgetApps(_channel);
      _isClosed = true;
    } on Exception catch (error) {
      debugPrint('Error: ${error.runtimeType}');
      _port.show();
    }
  }

  Future<void> _drain(Auth auth, Session session) async {
    bool mayTake() => !_isClosed && !_port.isPaused && auth.state is SignedIn;
    final ingest = NotificationIngest(
      session,
      _parser,
      channel: _channel,
      mayTake: mayTake,
    );

    while (mayTake()) {
      await ingest.drainOnce();
      // Without a connection it goes on trying.
      await Future.any([
        session.data.allSent(),
        _woken.future,
        auth.states.first,
      ]);
      if (!_woken.isCompleted) return;

      _woken = Completer();
    }
  }
}
