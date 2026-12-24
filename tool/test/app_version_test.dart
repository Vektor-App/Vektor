import 'dart:io';

import 'package:test/test.dart';
import 'package:yaml/yaml.dart';

void main() {
  ProcessResult run(String tag) =>
      Process.runSync('tool/app_version.sh', [tag]);

  // Before the image, and without a checkout.
  final release =
      loadYaml(File('.github/workflows/release.yml').readAsStringSync()) as Map;
  final step = (((release['jobs'] as Map)['verify'] as Map)['steps'] as List)
      .cast<Map<Object?, Object?>>()
      .singleWhere((step) => step['name'] == 'The tag is a version');
  int verify(String tag) => Process.runSync(
    'bash',
    ['-e', '-c', step['run']! as String],
    environment: {'GITHUB_REF_NAME': tag},
  ).exitCode;

  test('S-30: a later tag has a higher versionCode within the limit', () {
    final codes = <int>[];

    for (final tag in [
      'v0.0.1',
      'v0.4.0',
      'v0.4.1',
      'v0.4.999',
      'v0.5.0',
      'v0.10.0',
      'v0.999.999',
      'v1.0.0',
      'v999.999.999',
    ]) {
      final [name, code] = (run(tag).stdout as String).trim().split(' ');
      expect('v$name', tag);
      expect(verify(tag), 0);
      codes.add(int.parse(code));
    }

    expect(codes, orderedEquals(codes.toSet().toList()..sort()));
    expect(codes.first, greaterThan(0));
    expect(codes.last, lessThanOrEqualTo(2100000000));
  });

  for (final tag in [
    'v0.0.0',
    'v1.2',
    'v1.2.3-rc1',
    'v1.1000.0',
    'v1.02.3',
    '1.2.3',
    'v1.2.3\nv1.2.4',
  ]) {
    test('S-30: "$tag" is refused', () {
      final result = run(tag);

      expect(result.exitCode, 1);
      expect(result.stdout, isEmpty);
      expect(verify(tag), 1);
    });
  }
}
