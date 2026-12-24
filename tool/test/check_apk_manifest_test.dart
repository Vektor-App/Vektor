import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:test/test.dart';
import 'package:yaml/yaml.dart';

const _permissions =
    '<uses-permission android:name="android.permission.INTERNET" />';
const _attributes =
    'android:allowBackup="false" android:fullBackupContent="false" '
    'android:dataExtractionRules="@ref/0x7f0b0000"';
const _launcher =
    '<activity android:name="app.vektor.MainActivity" '
    'android:exported="true" />';

void main() {
  // The job that signs has no checkout, so the check is written there again.
  final release =
      loadYaml(File('.github/workflows/release.yml').readAsStringSync()) as Map;
  final step = (((release['jobs'] as Map)['sign'] as Map)['steps'] as List)
      .cast<Map<Object?, Object?>>()
      .singleWhere((step) => step['name'] == 'Merged manifest');

  group('tool/check_apk_manifest.sh', () {
    _test(['${Directory.current.path}/tool/check_apk_manifest.sh']);
  });
  group('release.yml', () {
    _test(['bash', '-euo', 'pipefail', '-c', step['run']! as String]);
  });
}

void _test(List<String> command) {
  late Directory root;

  // A stand-in for apkanalyzer of the Android SDK: the "APK" is the manifest.
  setUp(() => root = Directory.systemTemp.createTempSync('apk_manifest_test'));
  tearDown(() => root.deleteSync(recursive: true));

  ({int exitCode, String stderr}) check({
    String permissions = _permissions,
    String attributes = _attributes,
    String components = '',
    String package = 'app.vektor',
    String elements = '',
    String manifestAttributes = '',
  }) {
    final apk = File(p.join(root.path, 'unsigned/app-release.apk'))
      ..createSync(recursive: true)
      ..writeAsStringSync(
        '<manifest xmlns:android="http://schemas.android.com/apk/res/android" '
        'package="$package" $manifestAttributes>$permissions$elements'
        '<application $attributes>$_launcher$components</application>'
        '</manifest>',
      );
    final analyzer = File(
      p.join(root.path, 'cmdline-tools/latest/bin/apkanalyzer'),
    );
    analyzer
      ..createSync(recursive: true)
      ..writeAsStringSync('#!/bin/sh\ncat "\$3"\n');
    Process.runSync('chmod', ['+x', analyzer.path]);

    final result = Process.runSync(
      command.first,
      [...command.skip(1), apk.path],
      workingDirectory: root.path,
      environment: {'ANDROID_HOME': root.path},
    );

    return (exitCode: result.exitCode, stderr: result.stderr as String);
  }

  void expectRefused(({int exitCode, String stderr}) result, String message) {
    expect(result.stderr, contains(message));
    expect(result.exitCode, 1);
  }

  test('passes on the expected manifest', () {
    final result = check(
      components:
          '<provider android:name="androidx.startup.InitializationProvider" '
          'android:exported="false" />',
    );

    expect(result, (exitCode: 0, stderr: ''));
  });

  test('fails on an exported component outside the allowlist', () {
    expectRefused(
      check(
        components:
            '<service android:name="com.example.Service" '
            'android:exported="true" />',
      ),
      'exported service com.example.Service',
    );
  });

  test('fails on an intent filter without android:exported', () {
    expectRefused(
      check(
        components:
            '<receiver android:name="com.example.Receiver">'
            '<intent-filter /></receiver>',
      ),
      'exported receiver com.example.Receiver',
    );
  });

  for (final name in [
    'pl.leancode.patrol.PatrolService',
    'androidx.test.core.app.InstrumentationActivityInvoker',
    'dev.flutter.plugins.integration_test.TestActivity',
  ]) {
    test('fails on the test component $name', () {
      expectRefused(
        check(
          components:
              '<activity android:name="$name" android:exported="false" />',
        ),
        'test component $name',
      );
    });
  }

  test('fails on an exported component with the name of an allowed one', () {
    expectRefused(
      check(
        components:
            '<service android:name="app.vektor.MainActivity" '
            'android:exported="true" />',
      ),
      'exported service app.vektor.MainActivity',
    );
  });

  test('fails on an instrumentation', () {
    expectRefused(
      check(elements: '<instrumentation android:name="com.example.Runner" />'),
      'test component com.example.Runner',
    );
  });

  test('fails on android:sharedUserId', () {
    expectRefused(
      check(manifestAttributes: 'android:sharedUserId="com.example.shared"'),
      'android:sharedUserId',
    );
  });

  test('fails on another package', () {
    expectRefused(check(package: 'app.vektor.debug'), 'app.vektor.debug');
  });

  for (final permissions in [
    '',
    _permissions.replaceFirst(' />', ' android:maxSdkVersion="30" />'),
    _permissions.replaceFirst('uses-permission', 'uses-permission-sdk-23'),
  ]) {
    test('fails without INTERNET on every version: "$permissions"', () {
      expectRefused(
        check(permissions: permissions),
        'android.permission.INTERNET',
      );
    });
  }

  test('fails on QUERY_ALL_PACKAGES', () {
    expectRefused(
      check(
        permissions:
            '$_permissions<uses-permission '
            'android:name="android.permission.QUERY_ALL_PACKAGES" />',
      ),
      'android.permission.QUERY_ALL_PACKAGES',
    );
  });

  for (final attribute in _attributes.split(' ')) {
    test('fails without $attribute', () {
      expectRefused(
        check(attributes: _attributes.replaceFirst(attribute, '')),
        attribute.split('=').first,
      );
    });
  }

  for (final attribute in [
    'android:debuggable="true"',
    'android:testOnly="true"',
    'android:usesCleartextTraffic="true"',
    'android:networkSecurityConfig="@ref/0x7f0b0001"',
  ]) {
    test('fails on $attribute', () {
      expectRefused(
        check(attributes: '$_attributes $attribute'),
        attribute.split('=').first,
      );
    });
  }
}
