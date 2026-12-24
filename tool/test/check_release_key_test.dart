import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../check_release_key.dart';

const _sign = r'''
jobs:
  sign:
    environment: release
    steps:
      - uses: actions/download-artifact@0
      - name: Merged manifest
        run: apkanalyzer
      - name: Sign
        run: apksigner
        env:
          KEY: ${{ secrets.ANDROID_KEYSTORE_BASE64 }}
      - uses: actions/upload-artifact@0
''';

void main() {
  late Directory root;

  setUp(() => root = Directory.systemTemp.createTempSync('release_key_test'));
  tearDown(() => root.deleteSync(recursive: true));

  List<String> check(String release, {String? ci}) {
    File(p.join(root.path, 'release.yml')).writeAsStringSync(release);
    if (ci != null) File(p.join(root.path, 'ci.yml')).writeAsStringSync(ci);

    return checkReleaseKey(root.path);
  }

  test('T-I11: passes on the workflows of the project', () {
    expect(checkReleaseKey('.github/workflows'), isEmpty);
  });

  test('T-I11: only sign may read the signing key', () {
    expect(check(_sign, ci: _sign), [
      'ci.yml, sign: reads the signing key',
      'ci.yml, sign: may run in the environment release',
    ]);
  });

  for (final (name, job, message) in [
    (
      'reads the key',
      r'steps: [{run: "${{ secrets.android_key_password }}"}]',
      'release.yml, other: reads the signing key',
    ),
    (
      'reads every secret',
      r'steps: [{run: "${{ toJSON(secrets) }}"}]',
      'release.yml, other: reads every secret',
    ),
    (
      'passes every secret on',
      'secrets: inherit',
      'release.yml, other: reads every secret',
    ),
    (
      'runs in the environment',
      'environment: {name: release}',
      'release.yml, other: may run in the environment release',
    ),
    (
      'runs in the environment in another case',
      'environment: Release',
      'release.yml, other: may run in the environment release',
    ),
    (
      'has an environment from an expression',
      r'environment: "${{ vars.NAME }}"',
      'release.yml, other: may run in the environment release',
    ),
    (
      'reads every secret by a filter',
      r'steps: [{run: "${{ join(secrets.*) }}"}]',
      'release.yml, other: reads every secret',
    ),
    (
      'reads a secret by an index',
      r'steps: [{run: "${{ secrets[vars.NAME] }}"}]',
      'release.yml, other: reads every secret',
    ),
  ]) {
    test('T-I11: fails when another job $name', () {
      expect(check('$_sign  other: {$job}\n'), [message]);
    });
  }

  test('T-I11: fails when the key is set for the whole workflow', () {
    expect(
      check('env: {KEY: "\${{ secrets.ANDROID_KEYSTORE_PASSWORD }}"}\n$_sign'),
      ['release.yml, outside the jobs: reads the signing key'],
    );
  });

  for (final (step, replacement) in [
    ('uses: actions/download-artifact@0', 'uses: actions/checkout@0'),
    ('name: Merged manifest', 'name: Other'),
  ]) {
    test('T-I11: fails when sign has "$replacement"', () {
      final found = check(_sign.replaceFirst(step, replacement));

      expect(found.single, startsWith('release.yml, sign: has the steps '));
    });
  }
}
