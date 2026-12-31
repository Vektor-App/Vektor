import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:test/test.dart';

const _l10n = 'app/lib/l10n';

void main() {
  late Directory root;

  // The check runs on the real files, each test breaks one of a copy.
  setUp(() {
    root = Directory.systemTemp.createTempSync('l10n_test');
    Directory(p.join(root.path, _l10n)).createSync(recursive: true);

    for (final path in [
      'app/l10n.yaml',
      for (final file in Directory(_l10n).listSync()) file.path,
    ]) {
      File(path).copySync(p.join(root.path, path));
    }
  });
  tearDown(() => root.deleteSync(recursive: true));

  void replace(String file, Pattern from, String to) {
    final target = File(p.join(root.path, _l10n, file));
    final content = target.readAsStringSync();
    final changed = content.replaceFirst(from, to);
    expect(changed, isNot(content));
    target.writeAsStringSync(changed);
  }

  ({int exitCode, String output}) check() {
    final result = Process.runSync('tool/check_l10n.sh', [root.path]);

    return (
      exitCode: result.exitCode,
      output: '${result.stdout}${result.stderr}',
    );
  }

  void expectRefused(String message) {
    final result = check();
    expect(result.output, contains(message));
    expect(result.exitCode, 1);
  }

  test('passes on the real files', () {
    expect(check(), (exitCode: 0, output: ''));
  });

  for (final language in ['ru', 'uk']) {
    test('S-3f: a text missing in one language fails the check: $language', () {
      replace('app_$language.arb', RegExp(r',\s*"appTitle": "[^"]*"'), '');

      expectRefused('No $language text for: appTitle');
    });
  }

  test('S-3f: a text that only the Russian file has fails the check', () {
    replace('app_ru.arb', '"appTitle"', '"extra": "", "appTitle"');

    expectRefused('No en text for: extra');
  });

  test('S-3f: an empty text fails the check', () {
    for (final (language, text) in [
      ('ru', ''),
      ('ru', ' '),
      ('ru', r'\u00a0\n'),
      ('uk', ''),
    ]) {
      replace(
        'app_$language.arb',
        RegExp('"appTitle": "[^"]*"'),
        '"appTitle": "$text"',
      );

      expectRefused('No $language text for: appTitle');
    }
  });

  test('fails when the generated files are old', () {
    replace('app_ru.arb', '"appTitle": "', '"appTitle": "New ');

    expectRefused('flutter gen-l10n');
  });
}
