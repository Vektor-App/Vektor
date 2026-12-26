@TestOn('browser')
library;

import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:test/test.dart';
import 'package:vektor_app/src/parse/parse_runner.dart';
import 'package:vektor_app/src/parse/read_notification.dart';
import 'package:vektor_app/src/parse/worker_parse_runner.dart';
import 'package:vektor_core/vektor_core.dart';

import 'runner_contract.dart';

/// Made by `tool/build_parse_worker.sh app/test/parse/parse_worker.js`.
final _worker = Uri.parse('/parse/parse_worker.js');

void main() {
  group('test_web_worker_parse_timeout', () {
    testRunner(() => WorkerParseRunner(_worker));
  });

  test('no worker is left behind', () async {
    final worker = globalContext['Worker']! as JSObject;
    final prototype = worker['prototype']! as JSObject;
    final terminate = prototype['terminate']! as JSFunction;
    var ended = 0;
    prototype['terminate'] = ((JSObject self) {
      ended++;
      terminate.callAsFunction(self);
    }).toJSCaptureThis;
    addTearDown(() => prototype['terminate'] = terminate);

    final eur = currencies['EUR']!;
    for (final (i, text) in ['x', slowText].indexed) {
      await readNotification(
        WorkerParseRunner(_worker),
        slowTemplate,
        text,
        eur,
      );
      expect(ended, i + 1);
    }
  });

  test(
    'a worker that never answers is a failure, the next one works',
    () async {
      final eur = currencies['EUR']!;
      final task = NotificationTask(slowTemplate, 'x', eur);

      await expectLater(
        WorkerParseRunner(
          Uri.parse('data:text/javascript,'),
          const Duration(milliseconds: 100),
        ).run(task, const Duration(seconds: 1)),
        throwsA(isA<ParseFailed>()),
      );
      expect(
        await WorkerParseRunner(_worker).run(task, const Duration(seconds: 1)),
        isA<Unrecognized>(),
      );
    },
  );

  test('a task begins when its worker is loaded', () async {
    final task = NotificationTask(slowTemplate, 'x', currencies['EUR']!);
    var starts = 0;

    await WorkerParseRunner(_worker)
        .run(task, const Duration(seconds: 1), onStart: () => starts++);
    expect(starts, 1);

    await expectLater(
      WorkerParseRunner(Uri.parse('/parse/no_such_file.js'))
          .run(task, const Duration(seconds: 1), onStart: () => starts++),
      throwsA(isA<ParseFailed>()),
    );
    expect(starts, 1);
  });

  test('a worker that does not load is a failure, not a wait', () {
    expect(
      WorkerParseRunner(Uri.parse('/parse/no_such_file.js')).run(
        NotificationTask(slowTemplate, 'x', currencies['EUR']!),
        const Duration(seconds: 1),
      ),
      throwsA(isA<ParseFailed>()),
    );
  });
}
