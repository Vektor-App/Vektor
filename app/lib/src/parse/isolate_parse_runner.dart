import 'dart:async';
import 'dart:convert';
import 'dart:isolate';

import 'parse_runner.dart';

/// The one of this platform.
ParseRunner openParseRunner() => const IsolateParseRunner();

/// Every task has an isolate of its own.
class IsolateParseRunner implements ParseRunner {
  const IsolateParseRunner();

  /// Ends with the last isolate that has called pdfium.
  static Future<void> _pdfium = Future.value();

  @override
  Future<T> run<T>(
    ParseTask<T> task,
    Duration timeout, {
    void Function()? onStart,
  }) async {
    onStart?.call();
    if (!task.usesPdfium) return _run(task, timeout, Completer());

    // A call of pdfium cannot be killed, only what comes after it. Until it
    // ends, the next file waits, and not for longer than its own timeout.
    final isFree = _pdfium;
    final exit = Completer<void>();
    _pdfium = Future.wait([isFree, exit.future]);

    try {
      await isFree.timeout(
        timeout,
        onTimeout: () => throw const ParseTimeout(),
      );
    } on ParseTimeout {
      exit.complete();
      rethrow;
    }

    return _run(task, timeout, exit);
  }

  static Future<T> _run<T>(
    ParseTask<T> task,
    Duration timeout,
    Completer<void> exit,
  ) async {
    final port = ReceivePort();
    final answer = Completer<TaskMessage?>();
    port.listen((message) {
      // Null comes at the end of the isolate, also after a kill.
      if (message == null) {
        port.close();
        exit.complete();
      }
      if (!answer.isCompleted) answer.complete(message as TaskMessage?);
    });
    final Isolate isolate;
    try {
      isolate = await Isolate.spawn(_perform, (
        port.sendPort,
        (json: jsonEncode(task.toJson()), files: task.files),
      ), onExit: port.sendPort);
    } on Object {
      // No isolate, so nothing will come to the port.
      port.close();
      exit.complete();
      throw const ParseFailed();
    }

    final timer = Timer(timeout, () {
      isolate.kill(priority: Isolate.immediate);
      if (!answer.isCompleted) answer.completeError(const ParseTimeout());
    });

    try {
      final result = await answer.future;
      if (result == null) throw const ParseFailed();

      return task.readResult(jsonDecode(result.json), result.files);
    } finally {
      timer.cancel();
    }
  }

  static Future<void> _perform((SendPort, TaskMessage) message) async {
    final (port, task) = message;
    // Gives the memory over instead of a copy.
    Isolate.exit(port, await performTask(task));
  }
}
