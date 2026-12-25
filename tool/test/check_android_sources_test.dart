import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:test/test.dart';

const _main = 'app/android/app/src/main';
const _manifest = '$_main/AndroidManifest.xml';
const _rules = '$_main/res/xml/data_extraction_rules.xml';

void main() {
  late Directory root;

  // The checks run on the real files, each test breaks one line of a copy.
  setUp(() {
    root = Directory.systemTemp.createTempSync('android_sources_test');

    for (final path in [_manifest, _rules]) {
      File(p.join(root.path, path))
        ..createSync(recursive: true)
        ..writeAsStringSync(File(path).readAsStringSync());
    }
  });
  tearDown(() => root.deleteSync(recursive: true));

  void replace(String path, Pattern from, String to) {
    final file = File(p.join(root.path, path));
    final content = file.readAsStringSync();
    final changed = content.replaceFirst(from, to);
    expect(changed, isNot(content));
    file.writeAsStringSync(changed);
  }

  ({int exitCode, String stderr}) check() {
    final result = Process.runSync('tool/check_android_sources.sh', [
      root.path,
    ]);

    return (exitCode: result.exitCode, stderr: result.stderr as String);
  }

  void expectRefused(String message) {
    final result = check();
    expect(result.stderr, contains(message));
    expect(result.exitCode, 1);
  }

  test('passes on the real files', () {
    expect(check(), (exitCode: 0, stderr: ''));
  });

  for (final attribute in [
    'android:allowBackup="false"',
    'android:fullBackupContent="false"',
    'android:dataExtractionRules="@xml/data_extraction_rules"',
  ]) {
    test('fails without $attribute', () {
      replace(_manifest, attribute, '');

      expectRefused(attribute);
    });
  }

  test('fails on a second exported component', () {
    replace(
      _manifest,
      '</application>',
      '<service android:name=".Extra" android:exported="true"/></application>',
    );

    expectRefused('exported service .Extra is not in the allowlist');
  });

  test('fails when others can start the listener', () {
    replace(
      _manifest,
      RegExp(r'android:permission="[^"]*LISTENER_SERVICE"'),
      '',
    );

    expectRefused(
      'exported service .VektorListenerService must be protected by '
      'android.permission.BIND_NOTIFICATION_LISTENER_SERVICE',
    );
  });

  test('fails when another component is exported instead of the launcher', () {
    replace(_manifest, 'android:exported="true"', 'android:exported="false"');
    replace(
      _manifest,
      '</application>',
      '<service android:name=".MainActivity" android:exported="true"/>'
          '</application>',
    );

    expectRefused('exported service .MainActivity is not in the allowlist');
  });

  for (final path in [
    'app/android/app/src/main/res/xml-v31/data_extraction_rules.xml',
    'app/android/app/src/release/res/xml/data_extraction_rules.xml',
  ]) {
    test('fails on a second set of rules in $path', () {
      File(p.join(root.path, path))
        ..createSync(recursive: true)
        ..writeAsStringSync(File(_rules).readAsStringSync());

      expectRefused('$path overrides the rules');
    });
  }

  for (final section in ['cloud-backup', 'device-transfer']) {
    for (final domain in [
      'root',
      'file',
      'database',
      'sharedpref',
      'external',
      'device_root',
      'device_file',
      'device_database',
      'device_sharedpref',
    ]) {
      test('fails when $section does not exclude $domain', () {
        replace(
          _rules,
          RegExp('(?<=<$section>[^]*)<exclude domain="$domain" path="."/>'),
          '',
        );

        expectRefused('$section must exclude $domain');
      });
    }

    test('fails without $section', () {
      replace(_rules, RegExp('<$section>[^]*</$section>'), '');

      expectRefused('$section must exclude root');
    });

    test('fails when $section excludes only a part of a domain', () {
      replace(
        _rules,
        RegExp('(?<=<$section>\\s*)<exclude domain="root" path="."/>'),
        '<exclude domain="root" path="cache"/>',
      );

      expectRefused('$section must exclude root');
    });
  }
}
