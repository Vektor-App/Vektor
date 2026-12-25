import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';

import 'parse_runner.dart';

/// Every task has a Web Worker of its own: `web/parse_worker.dart`.
class WorkerParseRunner implements ParseRunner {
  WorkerParseRunner([
    Uri? script,
    this._loadTimeout = const Duration(seconds: 30),
  ]) : _script = script ?? Uri.parse('/parse_worker.js');

  final Uri _script;

  /// A slow connection is not a slow rule, so the script has a time of its own.
  final Duration _loadTimeout;

  @override
  Future<T> run<T>(ParseTask<T> task, Duration timeout) async {
    final answer = Completer<String?>();
    final worker = _Worker('$_script');
    var isReady = false;
    var timer = Timer(_loadTimeout, () {
      if (!answer.isCompleted) answer.complete(null);
    });

    worker
      ..onerror = ((JSAny _) {
        if (!answer.isCompleted) answer.complete(null);
      }).toJS
      ..onmessage = ((_MessageEvent event) {
        // The first message says that the script is loaded.
        if (!isReady) {
          isReady = true;
          timer.cancel();
          timer = Timer(timeout, () {
            if (!answer.isCompleted) {
              answer.completeError(const ParseTimeout());
            }
          });
          worker.postMessage(jsonEncode(task.toJson()).toJS);
        } else if (!answer.isCompleted) {
          answer.complete((event.data as JSString?)?.toDart);
        }
      }).toJS;

    try {
      final json = await answer.future;
      if (json == null) throw const ParseFailed();

      return task.readResult(jsonDecode(json));
    } finally {
      timer.cancel();
      worker.terminate();
    }
  }
}

@JS('Worker')
extension type _Worker._(JSObject _) implements JSObject {
  external _Worker(String url);

  external set onmessage(JSFunction handler);
  external set onerror(JSFunction handler);
  external void postMessage(JSAny? message);
  external void terminate();
}

extension type _MessageEvent._(JSObject _) implements JSObject {
  external JSAny? get data;
}
