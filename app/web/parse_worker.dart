import 'dart:js_interop';

import 'package:vektor_app/src/parse/parse_runner.dart';

/// The Web Worker of `WorkerParseRunner`, compiled to `parse_worker.js` by
/// `tool/build_parse_worker.sh`.
void main() {
  _onMessage = ((_MessageEvent event) {
    _postMessage(performTask((event.data! as JSString).toDart)?.toJS);
  }).toJS;
  // Ready for the task.
  _postMessage(null);
}

@JS('onmessage')
external set _onMessage(JSFunction handler);

@JS('postMessage')
external void _postMessage(JSAny? message);

extension type _MessageEvent._(JSObject _) implements JSObject {
  external JSAny? get data;
}
