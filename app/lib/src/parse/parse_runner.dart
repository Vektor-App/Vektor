import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import '../import/unpack_task.dart';
import 'read_notification.dart';
import 'statement_parser.dart';
import 'statement_trial.dart';
import 'template_matcher.dart';
import 'template_preview.dart';

/// Runs a [ParseTask] where it can be killed: a rule of a template can take
/// longer than anybody waits (D-12).
abstract interface class ParseRunner {
  /// Throws [ParseTimeout] when the task has not ended after [timeout], and
  /// [ParseFailed] when it cannot be done. The time goes from [onStart]: what
  /// has to be loaded first is not in it.
  Future<T> run<T>(
    ParseTask<T> task,
    Duration timeout, {
    void Function()? onStart,
  });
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

/// A task or its result on the way: a Web Worker shares no code or memory with
/// the page, so everything goes there and back as JSON, and the contents of the
/// files next to it.
typedef TaskMessage = ({String json, List<Uint8List> files});

/// What to parse.
abstract class ParseTask<T> {
  const ParseTask();

  /// Whether the task calls pdfium, which two isolates cannot do at once.
  bool get usesPdfium => false;

  /// With the `type` that [performTask] knows.
  Map<String, Object?> toJson();

  List<Uint8List> get files => const [];

  T readResult(Object? json, List<Uint8List> files);
}

/// Of the isolate and of the worker: a task to its result. Null when it cannot
/// be done; an error would be printed with the text in it.
///
/// Calls [onStart] when everything is loaded: the time of the task goes from
/// here.
Future<TaskMessage?> performTask(
  TaskMessage task, {
  void Function()? onStart,
}) async {
  try {
    final json = jsonDecode(task.json) as Map<String, Object?>;

    switch (json['type']) {
      case NotificationTask.type:
        onStart?.call();

        return (
          json: jsonEncode(NotificationTask.perform(json)),
          files: const <Uint8List>[],
        );
      case DraftTask.type:
        onStart?.call();

        return (
          json: jsonEncode(DraftTask.perform(json)),
          files: const <Uint8List>[],
        );
      case PreviewTask.type:
        onStart?.call();

        return (
          json: jsonEncode(PreviewTask.perform(json)),
          files: const <Uint8List>[],
        );
      case UnpackTask.type:
        return await UnpackTask.perform(json, task.files.single, onStart);
      case StatementTask.type:
        onStart?.call();

        return (
          json: jsonEncode(StatementTask.perform(json, task.files)),
          files: const <Uint8List>[],
        );
      case StatementTrialTask.type:
        onStart?.call();

        return (
          json: jsonEncode(StatementTrialTask.perform(json, task.files)),
          files: const <Uint8List>[],
        );
      case MatchTask.type:
        onStart?.call();

        return (
          json: jsonEncode(MatchTask.perform(json, task.files)),
          files: const <Uint8List>[],
        );
      default:
        return null;
    }
  } on Object {
    return null;
  }
}
