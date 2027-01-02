import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:test/test.dart';
import 'package:yaml/yaml.dart';

const _permissions =
    '<uses-permission android:name="android.permission.INTERNET" />'
    '<uses-permission android:name="android.permission.POST_NOTIFICATIONS" />';
const _attributes =
    'android:allowBackup="false" android:fullBackupContent="false" '
    'android:dataExtractionRules="@ref/0x7f0b0000"';
const _activity =
    '<activity android:name="app.vektor.VektorActivity" '
    'android:exported="false" />';
const _launcher =
    '<intent-filter><action android:name="android.intent.action.MAIN" />'
    '<category android:name="android.intent.category.LAUNCHER" />'
    '</intent-filter>';
final _icons = [
  for (final (name, isEnabled) in [
    ('MainActivity', true), //
    ('IconSea', false), ('IconForest', false), ('IconGraphite', false),
  ])
    '<activity-alias android:name="app.vektor.$name" android:exported="true" '
        'android:enabled="$isEnabled" '
        'android:targetActivity="app.vektor.VektorActivity">'
        '$_launcher</activity-alias>',
].join();
const _listener =
    '<service android:name="app.vektor.VektorListenerService" '
    'android:exported="true" android:permission='
    '"android.permission.BIND_NOTIFICATION_LISTENER_SERVICE" />';
const _workManager = {
  '<service android:name='
          '"androidx.work.impl.background.systemjob.SystemJobService" ':
      'android.permission.BIND_JOB_SERVICE',
  '<receiver android:name='
          '"androidx.work.impl.diagnostics.DiagnosticsReceiver" ':
      'android.permission.DUMP',
};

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
    String listener = _listener,
    String activity = _activity,
    String? icons,
    String package = 'app.vektor',
    String elements = '',
    String manifestAttributes = '',
  }) {
    final apk = File(p.join(root.path, 'unsigned/app-release.apk'))
      ..createSync(recursive: true)
      ..writeAsStringSync(
        '<manifest xmlns:android="http://schemas.android.com/apk/res/android" '
        'package="$package" $manifestAttributes>$permissions$elements'
        '<application $attributes>$activity${icons ?? _icons}$listener'
        '$components</application>'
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
      permissions:
          '$_permissions${[
            for (final name in [
              'ACCESS_NETWORK_STATE', 'FOREGROUND_SERVICE', //
              'RECEIVE_BOOT_COMPLETED', 'WAKE_LOCK',
            ]) '<uses-permission android:name="android.permission.$name" />',
          ].join()}',
      components:
          '<provider android:name="androidx.startup.InitializationProvider" '
          'android:exported="false" />'
          '${[for (final MapEntry(:key, :value) in _workManager.entries) '$key android:exported="true" android:permission="$value" />'].join()}',
    );

    expect(result, (exitCode: 0, stderr: ''));
  });

  for (final listener in [
    '',
    _listener.replaceFirst('exported="true"', 'exported="false"'),
  ]) {
    test('fails without the listener that Android can start: "$listener"', () {
      expectRefused(
        check(listener: listener),
        'service app.vektor.VektorListenerService is not exported',
      );
    });
  }

  for (final permission in [
    '',
    'android:permission="android.permission.INTERNET"',
  ]) {
    test('fails when others can start the listener: "$permission"', () {
      expectRefused(
        check(
          listener: _listener.replaceFirst(
            RegExp('android:permission="[^"]*"'),
            permission,
          ),
        ),
        'exported service app.vektor.VektorListenerService must be protected by '
        'android.permission.BIND_NOTIFICATION_LISTENER_SERVICE',
      );
    });
  }

  for (final MapEntry(:key, :value) in _workManager.entries) {
    test('fails when others can start $key', () {
      expectRefused(
        check(components: '$key android:exported="true" />'),
        'must be protected by $value',
      );
    });
  }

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

  // T-I10, D-22.
  test('fails when others can start the activity', () {
    expectRefused(
      check(activity: _activity.replaceFirst('"false"', '"true"')),
      'exported activity app.vektor.VektorActivity is not in the allowlist',
    );
  });

  test('fails on a fifth icon', () {
    expectRefused(
      check(
        icons: '$_icons${_icons.replaceAll('app.vektor.', 'app.vektor.X')}',
      ),
      'exported activity-alias app.vektor.XIconSea is not in the allowlist',
    );
  });

  test('fails on another component with a launcher icon', () {
    for (final exported in ['true', 'false']) {
      expectRefused(
        check(
          components:
              '<activity android:name="com.example.Activity" '
              'android:exported="$exported">$_launcher</activity>',
        ),
        'activity com.example.Activity must not have a launcher icon',
      );
    }
  });

  for (final name in [
    'MainActivity',
    'IconSea',
    'IconForest',
    'IconGraphite',
  ]) {
    final icon = RegExp(
      '<activity-alias android:name="app.vektor.$name".*?</activity-alias>',
    ).stringMatch(_icons)!;
    String change(Pattern from, String to) {
      final changed = icon.replaceFirst(from, to);
      expect(changed, isNot(icon));

      return _icons.replaceFirst(icon, changed);
    }

    test('fails without the icon $name', () {
      expectRefused(
        check(icons: _icons.replaceFirst(icon, '')),
        'activity-alias app.vektor.$name is missing',
      );
    });

    final isEnabled = name == 'MainActivity';

    for (final enabled in [
      'android:enabled="${!isEnabled}"',
      'android:enabled="@ref/0x7f040001"',
      '',
    ]) {
      test('fails when $name has not its own enabled: "$enabled"', () {
        expectRefused(
          check(icons: change(RegExp('android:enabled="[^"]*"'), enabled)),
          'activity-alias app.vektor.$name must have '
          'android:enabled="$isEnabled"',
        );
      });
    }

    test('fails when $name opens another activity', () {
      expectRefused(
        check(icons: change('VektorActivity', 'OtherActivity')),
        'activity-alias app.vektor.$name must have '
        'android:targetActivity="app.vektor.VektorActivity"',
      );
    });

    test('fails when nobody can start $name', () {
      expectRefused(
        check(icons: change('exported="true"', 'exported="false"')),
        'activity-alias app.vektor.$name must have android:exported="true"',
      );
    });

    for (final (what, filters) in [
      ('a second intent filter', '$_launcher<intent-filter />'),
      ('two launcher filters', '$_launcher$_launcher'),
      ('no intent filter', ''),
      (
        'more in its filter',
        _launcher.replaceFirst(
          '</intent-filter>',
          '<data android:scheme="https" /></intent-filter>',
        ),
      ),
      ('less in its filter', _launcher.replaceFirst(RegExp('<cat.*?>'), '')),
    ]) {
      test('fails on $name with $what', () {
        expectRefused(
          check(icons: change(_launcher, filters)),
          'activity-alias app.vektor.$name must have one intent filter, '
          'MAIN and LAUNCHER',
        );
      });
    }
  }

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

  for (final permission in ['INTERNET', 'POST_NOTIFICATIONS']) {
    final element =
        '<uses-permission android:name="android.permission.$permission" />';

    for (final changed in [
      '',
      element.replaceFirst(' />', ' android:maxSdkVersion="30" />'),
      element.replaceFirst('uses-permission', 'uses-permission-sdk-23'),
    ]) {
      test('fails without $permission on every version: "$changed"', () {
        expectRefused(
          check(permissions: _permissions.replaceFirst(element, changed)),
          'android.permission.$permission is missing',
        );
      });
    }
  }

  for (final permission in ['QUERY_ALL_PACKAGES', 'READ_SMS']) {
    test('fails on the permission $permission', () {
      expectRefused(
        check(
          permissions:
              '$_permissions<uses-permission '
              'android:name="android.permission.$permission" />',
        ),
        'android.permission.$permission is not allowed',
      );
    });
  }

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
