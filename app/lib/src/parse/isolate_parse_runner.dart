import 'dart:async';
import 'dart:convert';
import 'dart:isolate';

import 'parse_runner.dart';

/// Every task has an isolate of its own.
class IsolateParseRunner implements ParseRunner {
  const IsolateParseRunner();

  @override
  Future<T> run<T>(ParseTask<T> task, Duration timeout) async {
    final port = ReceivePort();
    Timer? timer;
    var isLate = false;

    try {
      final isolate = await Isolate.spawn(_perform, (
        port.sendPort,
        jsonEncode(task.toJson()),
      ), onExit: port.sendPort);
      timer = Timer(timeout, () {
        isLate = true;
        isolate.kill(priority: Isolate.immediate);
      });

      // The answer, or null from an isolate that has ended without one: after
      // a kill nothing goes on in the background.
      final answer = await port.first as (String?,)?;
      if (answer == null && isLate) throw const ParseTimeout();
      if (answer case (final json?,)) return task.readResult(jsonDecode(json));

      throw const ParseFailed();
    } finally {
      timer?.cancel();
      port.close();
    }
  }

  static void _perform((SendPort, String) message) {
    final (port, task) = message;
    port.send((performTask(task),));
  }
}
