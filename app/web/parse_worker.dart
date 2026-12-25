import 'dart:js_interop';

import 'package:vektor_app/src/parse/parse_runner.dart';
import 'package:vektor_app/src/parse/worker_message.dart';

/// The Web Worker of `WorkerParseRunner`, compiled to `parse_worker.js` by
/// `tool/build_parse_worker.sh`.
void main() {
  _onMessage = ((MessageEvent event) {
    _perform(readMessage(event)!);
  }).toJS;
}

/// Sends null when everything is loaded, and then the result.
Future<void> _perform(TaskMessage task) async {
  var isStarted = false;
  void start() {
    isStarted = true;
    _postMessage(null);
  }

  final result = await performTask(task, onStart: start);
  if (!isStarted) start();
  _postMessage(result == null ? null : writeMessage(result));
}

@JS('onmessage')
external set _onMessage(JSFunction handler);

@JS('postMessage')
external void _postMessage(JSAny? message);
