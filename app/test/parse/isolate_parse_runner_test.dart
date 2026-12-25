@TestOn('vm')
library;

import 'dart:collection';
import 'dart:isolate';
import 'dart:typed_data';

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

/// Cannot go to an isolate.
class _BrokenTask extends _PdfiumTask {
  _BrokenTask(super.template, super.text, super.currency);

  @override
  List<Uint8List> get files => _Files();
}

class _Files extends ListBase<Uint8List> {
  final port = ReceivePort()..close();

  @override
  int length = 0;

  @override
  Uint8List operator [](int index) => throw UnimplementedError();

  @override
  void operator []=(int index, Uint8List value) => throw UnimplementedError();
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

  test('a task that does not start lets the next one to pdfium', () async {
    final eur = currencies['EUR']!;
    const runner = IsolateParseRunner();
    const timeout = Duration(seconds: 5);

    await expectLater(
      runner.run(_BrokenTask(slowTemplate, 'x', eur), timeout),
      throwsA(isA<ParseFailed>()),
    );
    expect(
      await runner.run(_PdfiumTask(slowTemplate, 'x', eur), timeout),
      isA<Unrecognized>(),
    );
  });
}
