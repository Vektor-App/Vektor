import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:ui';

import '../local/capture_control.dart';

const _capture = 'vektor_capture';
const _paused = 'vektor_capture/paused';

/// A capture that lives answers sooner, unless the server is slow with the last
/// record.
const _timeout = Duration(seconds: 10);

/// Of the engine of the UI: it stops the capture for a sign-out.
class RemoteCapture implements CaptureControl {
  @override
  Future<void> pause() async {
    // First: a capture that starts now looks here after it can be found.
    final mark = RawReceivePort()..close();
    IsolateNameServer.removePortNameMapping(_paused);
    IsolateNameServer.registerPortWithName(mark.sendPort, _paused);

    final capture = IsolateNameServer.lookupPortByName(_capture);
    if (capture == null) return;

    final stopped = ReceivePort();
    capture.send(stopped.sendPort);

    try {
      await stopped.first.timeout(_timeout);
    } on TimeoutException {
      // Its engine is gone. If not, it finds the database closed.
      stopped.close();
    }
  }

  @override
  void resume() {
    IsolateNameServer.removePortNameMapping(_paused);
    IsolateNameServer.lookupPortByName(_capture)?.send(null);
  }

  @override
  void stopped() => IsolateNameServer.removePortNameMapping(_capture);
}

/// Of the engine of the capture.
class CapturePort {
  /// [onPause] completes when the session is closed.
  CapturePort({
    required Future<void> Function() onPause,
    required void Function() onResume,
  }) {
    _port.listen((message) async {
      if (message is! SendPort) return onResume();

      await onPause();
      message.send(null);
    });
    show();
  }

  final _port = ReceivePort();

  /// So that the other engine finds it.
  void show() {
    IsolateNameServer.removePortNameMapping(_capture);
    IsolateNameServer.registerPortWithName(_port.sendPort, _capture);
  }

  void hide() {
    if (IsolateNameServer.lookupPortByName(_capture) == _port.sendPort) {
      IsolateNameServer.removePortNameMapping(_capture);
    }
  }

  bool get isPaused => IsolateNameServer.lookupPortByName(_paused) != null;

  void close() {
    hide();
    _port.close();
  }
}

CaptureControl? openCaptureControl() =>
    Platform.isAndroid ? RemoteCapture() : null;
