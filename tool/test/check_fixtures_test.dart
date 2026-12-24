import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../check_fixtures.dart';

void main() {
  late Directory root;

  setUp(() => root = Directory.systemTemp.createTempSync('fixtures_test'));
  tearDown(() => root.deleteSync(recursive: true));

  List<String> check(String path, String content) {
    File(p.join(root.path, path))
      ..createSync(recursive: true)
      ..writeAsStringSync(content);

    return checkFixtures(root.path);
  }

  for (final number in [
    '4222222222222',
    '4111111111111111',
    '6304000000000000000',
  ]) {
    test('fails on a ${number.length}-digit number that passes Luhn', () {
      final found = check('app/test/fixtures/a.csv', 'x\ncard;$number;\n');

      expect(found, ['app/test/fixtures/a.csv:2']);
    });
  }

  test('passes on a number that fails Luhn', () {
    expect(check('app/test/fixtures/a.csv', '4111111111111112'), isEmpty);
  });

  test('passes on numbers shorter than 13 and longer than 19 digits', () {
    final content = '422222222222 ${'0' * 20}';

    expect(check('app/test/fixtures/a.csv', content), isEmpty);
  });

  test('ignores files outside fixtures', () {
    expect(check('app/test/a.csv', '4111111111111111'), isEmpty);
  });
}
