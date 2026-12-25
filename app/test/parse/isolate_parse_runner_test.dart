@TestOn('vm')
library;

import 'package:test/test.dart';
import 'package:vektor_app/src/parse/isolate_parse_runner.dart';
import 'package:vektor_app/src/parse/parse_runner.dart';
import 'package:vektor_app/src/parse/read_notification.dart';
import 'package:vektor_core/vektor_core.dart';

import 'runner_contract.dart';

class _PdfiumTask extends NotificationTask {
  _PdfiumTask(super.template, super.text, super.currency);

  @override
  bool get usesPdfium => true;
}

void main() {
  testRunner(IsolateParseRunner.new);

  test('a killed task lets the next one to pdfium', () async {
    final eur = currencies['EUR']!;
    const runner = IsolateParseRunner();

    await expectLater(
      runner.run(
        _PdfiumTask(slowTemplate, slowText, eur),
        const Duration(milliseconds: 100),
      ),
      throwsA(isA<ParseTimeout>()),
    );
    expect(
      await runner.run(
        _PdfiumTask(slowTemplate, 'x', eur),
        const Duration(seconds: 5),
      ),
      isA<Unrecognized>(),
    );
  });
}
