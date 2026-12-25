import 'dart:convert';

import 'read_notification.dart';

/// Runs a [ParseTask] where it can be killed: a rule of a template can take
/// longer than anybody waits (D-12).
abstract interface class ParseRunner {
  /// Throws [ParseTimeout] when the task has not ended after [timeout], and
  /// [ParseFailed] when it cannot be done.
  Future<T> run<T>(ParseTask<T> task, Duration timeout);
}

/// The errors have no details: those of a rule quote the text.
class ParseTimeout implements Exception {
  const ParseTimeout();

  @override
  String toString() => 'ParseTimeout';
}

class ParseFailed implements Exception {
  const ParseFailed();

  @override
  String toString() => 'ParseFailed';
}

/// What to parse. A Web Worker shares no code or memory with the page, so the
/// task and its result go there and back as JSON.
abstract class ParseTask<T> {
  const ParseTask();

  /// With the `type` that [performTask] knows.
  Map<String, Object?> toJson();

  T readResult(Object? json);
}

/// Of the isolate and of the worker: a task in JSON to its result in JSON. Null
/// when it cannot be done; an error would be printed with the text in it.
String? performTask(String task) {
  try {
    final json = jsonDecode(task) as Map<String, Object?>;

    return jsonEncode(switch (json['type']) {
      NotificationTask.type => NotificationTask.perform(json),
      _ => throw const ParseFailed(),
    });
  } on Object {
    return null;
  }
}
