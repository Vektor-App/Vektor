import 'dart:async';
import 'dart:convert';

import 'package:test/test.dart';
import 'package:vektor_app/src/parse/parse_runner.dart';
import 'package:vektor_app/src/parse/read_notification.dart';
import 'package:vektor_core/vektor_core.dart';

/// Takes longer than anybody waits.
final slowText = '${'a' * 60}!';
const slowTemplate = NotificationTemplate(
  package: 'com.example.bank',
  amount: r'(a+)+(?<amount>\d)',
);
const _template = NotificationTemplate(
  package: 'com.example.bank',
  amount: r'Purchase (?<amount>[\d.]+)',
  expenseIf: 'Purchase',
  skipIf: 'code',
);

const _dated = NotificationTemplate(
  package: 'com.example.bank',
  amount: r'Purchase (?<amount>[\d.]+)',
  expenseIf: 'Purchase',
);

/// The same for every [ParseRunner].
void testRunner(ParseRunner Function() create) {
  final eur = currencies['EUR']!;
  Future<NotificationResult> read(
    ParseRunner runner,
    NotificationTemplate template,
    String text,
  ) => readNotification(runner, template, text, eur);

  test('gives what the template finds', () async {
    final runner = create();
    final found = await read(runner, _template, 'Purchase 23.60');

    expect((found as Recognized).parsed.amount, Money(-2360, eur));
    expect(await read(runner, _template, 'Hello'), isA<Unrecognized>());
    expect(await read(runner, _template, 'The code: 1'), isA<Skipped>());
  });

  test('knows the day of the notification', () async {
    Future<NotificationResult> readOn(int day) => readNotification(
      create(),
      _dated,
      'Purchase 5.00 24.12.2026',
      eur,
      postedOn: LocalDate(2026, 12, day),
    );

    expect(await readOn(24), isA<Recognized>());
    expect(await readOn(23), isA<Unrecognized>());
  });

  test('S-18f test_catastrophic_regex_times_out_as_unrecognized: killed after 1 s, '
      'the interface goes on, the next text is read', () async {
    final runner = create();

    for (var i = 0; i < 3; i++) {
      final watch = Stopwatch()..start();
      var frames = 0;
      final drawing = Timer.periodic(
        const Duration(milliseconds: 16),
        (_) => frames++,
      );

      expect(await read(runner, slowTemplate, slowText), isA<Unrecognized>());
      drawing.cancel();

      expect(watch.elapsed, greaterThan(const Duration(milliseconds: 990)));
      expect(watch.elapsed, lessThan(const Duration(seconds: 5)));
      expect(frames, greaterThan(20));
      expect(await read(runner, _template, 'Purchase 1.00'), isA<Recognized>());
    }
  });

  test('a slow text does not hold up another one', () async {
    final runner = create();
    final slow = read(runner, slowTemplate, slowText);
    var isSlowDone = false;
    final done = slow.then((_) => isSlowDone = true);

    expect(await read(runner, _template, 'Purchase 1.00'), isA<Recognized>());
    expect(isSlowDone, isFalse);
    await done;
  });

  test('a failure says nothing of the text', () async {
    const broken = NotificationTemplate(package: 'x', amount: '(');
    final task = NotificationTask(broken, 'secret 4821', eur);

    // An error that leaves it is printed.
    for (final json in [
      jsonEncode(task.toJson()),
      '{"type":"secret"}',
      'secret',
    ]) {
      expect(await performTask((json: json, files: const [])), isNull);
    }

    await expectLater(
      create().run(task, const Duration(seconds: 1)),
      throwsA(isA<ParseFailed>().having((e) => '$e', 'text', 'ParseFailed')),
    );
    await expectLater(
      create().run(
        NotificationTask(slowTemplate, slowText, eur),
        const Duration(milliseconds: 100),
      ),
      throwsA(isA<ParseTimeout>().having((e) => '$e', 'text', 'ParseTimeout')),
    );
    expect(await read(create(), broken, 'x'), isA<Unrecognized>());
  });
}
