import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';

import 'parse_runner.dart';
import 'worker_message.dart';

/// The one of this platform.
ParseRunner openParseRunner() => WorkerParseRunner();

/// Every task has a Web Worker of its own: `web/parse_worker.dart`.
class WorkerParseRunner implements ParseRunner {
  WorkerParseRunner([
    Uri? script,
    this._loadTimeout = const Duration(minutes: 1),
  ]) : _script = script ?? Uri.parse('/parse_worker.js');

  final Uri _script;

  /// A slow connection is not a slow rule, so the script has a time of its own.
  final Duration _loadTimeout;

  @override
  Future<T> run<T>(
    ParseTask<T> task,
    Duration timeout, {
    void Function()? onStart,
  }) async {
    final answer = Completer<TaskMessage?>();
    final worker = _Worker('$_script');
    var isStarted = false;
    var timer = Timer(_loadTimeout, () {
      if (!answer.isCompleted) answer.complete(null);
    });

    worker
      ..onerror = ((JSAny _) {
        if (!answer.isCompleted) answer.complete(null);
      }).toJS
      ..onmessage = ((MessageEvent event) {
        // The first message says that everything is loaded.
        if (!isStarted) {
          isStarted = true;
          onStart?.call();
          timer.cancel();
          timer = Timer(timeout, () {
            if (!answer.isCompleted) {
              answer.completeError(const ParseTimeout());
            }
          });
        } else if (!answer.isCompleted) {
          answer.complete(readMessage(event));
        }
      }).toJS
      ..postMessage(
        writeMessage((json: jsonEncode(task.toJson()), files: task.files)),
      );

    try {
      final result = await answer.future;
      if (result == null) throw const ParseFailed();

      return task.readResult(jsonDecode(result.json), result.files);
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
