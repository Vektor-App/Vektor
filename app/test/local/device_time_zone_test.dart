import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vektor_app/src/local/device_time_zone.dart';
import 'package:vektor_app/src/local/time_zones.dart';

const _channel = MethodChannel('flutter_timezone');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  void answer(Future<Object?> Function() answer) {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(_channel, (_) => answer());
    addTearDown(() => messenger.setMockMethodCallHandler(_channel, null));
  }

  test('an old name becomes the current one', () async {
    for (final (name, current) in [
      ('Europe/Kiev', 'Europe/Kyiv'),
      ('Asia/Calcutta', 'Asia/Kolkata'),
      ('America/Buenos_Aires', 'America/Argentina/Buenos_Aires'),
      ('US/Pacific', 'America/Los_Angeles'),
      ('Pacific/Truk', 'Pacific/Chuuk'),
      ('GMT', 'UTC'),
      ('Etc/UTC', 'UTC'),
      ('Europe/Berlin', 'Europe/Berlin'),
      // Also a link in tzdb, but a current name.
      ('Europe/Amsterdam', 'Europe/Amsterdam'),
    ]) {
      answer(() async => name);

      expect(await readDeviceTimeZone(), current, reason: name);
    }
  });

  test('every old name leads to one that can be chosen', () {
    expect(timeZones.toSet(), containsAll(renamedTimeZones.values.toSet()));
    expect(
      timeZones.toSet().intersection(renamedTimeZones.keys.toSet()),
      isEmpty,
    );
  });

  test('without a known name the user chooses', () async {
    for (final name in ['', 'Mars/Olympus', 'GMT+03:00', null]) {
      answer(() async => name);

      expect(await readDeviceTimeZone(), isNull, reason: '$name');
    }

    answer(() => throw PlatformException(code: 'unavailable'));
    expect(await readDeviceTimeZone(), isNull);
  });

  test('Linux says UTC also when it does not know', () async {
    for (final (platform, zone) in [
      (TargetPlatform.linux, null),
      (TargetPlatform.android, 'UTC'),
    ]) {
      debugDefaultTargetPlatformOverride = platform;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);

      for (final name in ['UTC', 'Etc/UTC']) {
        answer(() async => name);

        expect(await readDeviceTimeZone(), zone, reason: '$platform $name');
      }
    }

    // A browser tells what it knows.
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;
    answer(() async => 'UTC');
    expect(await readDeviceTimeZone(isWeb: true), 'UTC');

    answer(() async => 'Europe/Berlin');
    expect(await readDeviceTimeZone(), 'Europe/Berlin');
  });

  test('a platform without an answer does not stop the start', () async {
    expect(await readDeviceTimeZone(), isNull);
  });
}
