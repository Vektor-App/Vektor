import 'dart:js_interop';
import 'dart:typed_data';

import 'parse_runner.dart';

/// `[json, file, file…]` between the page and the worker.
JSArray<JSAny> writeMessage(TaskMessage message) =>
    [message.json.toJS, for (final file in message.files) file.toJS].toJS;

TaskMessage? readMessage(MessageEvent event) {
  if (event.data == null) return null;

  final [json, ...files] = (event.data! as JSArray<JSAny>).toDart;

  return (
    json: (json as JSString).toDart,
    files: <Uint8List>[for (final file in files) (file as JSUint8Array).toDart],
  );
}

extension type MessageEvent._(JSObject _) implements JSObject {
  external JSAny? get data;
}
