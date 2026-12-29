import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vektor_app/testing.dart';

import 'notification_channel_contract.dart';

const _channel = MethodChannel('vektor/notifications');

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();

  group('FakeNotificationChannel', () {
    for (final MapEntry(key: name, value: check)
        in notificationChannelContract.entries) {
      test(name, () => check(_FakePhone()));
    }

    test('without the access nothing is caught', () async {
      final phone = _FakePhone();
      await phone.channel.setWatchedPackages([phone.package]);

      await phone.post('one', title: 'Bank', text: 'paid_30');

      expect(await phone.channel.drain().toList(), isEmpty);
    });
  });

  // The Android side itself is tested on the emulator.
  group('NotificationChannel', () {
    void answer(Future<Object?> Function(MethodCall call) handler) {
      final messenger = binding.defaultBinaryMessenger
        ..setMockMethodCallHandler(_channel, handler);
      addTearDown(() => messenger.setMockMethodCallHandler(_channel, null));
    }

    void call() => binding.channelBuffers.push(
      _channel.name,
      _channel.codec.encodeMethodCall(const MethodCall('caught')),
      (_) {},
    );

    test('a call from before the listener is not lost', () async {
      final channel = NotificationChannel();
      var calls = 0;

      call();
      final listener = channel.caught.listen((_) => calls++);
      await pumpEventQueue();
      expect(calls, 1);

      call();
      await pumpEventQueue();
      expect(calls, 2);
      await listener.cancel();
    });

    test(
      'the shown ones are counted again after a look at their list',
      () async {
        var count = 40;
        answer((call) async => {'com.bank': count});
        final seen = <int?>[];
        final listener = NotificationChannel().shownCounts.listen(
          (counts) => seen.add(counts['com.bank']),
        );
        await pumpEventQueue();

        count = 5;
        // The list only takes the focus.
        for (final state in [
          AppLifecycleState.inactive,
          AppLifecycleState.resumed,
        ]) {
          binding.handleAppLifecycleStateChanged(state);
        }
        await pumpEventQueue();
        expect(seen, [40, 5]);
        await listener.cancel();
      },
    );

    test('the access is asked for again when the user comes back', () async {
      var isGranted = false;
      var asked = 0;
      answer((call) async {
        asked++;
        return isGranted;
      });
      final seen = <bool>[];
      final listener = NotificationChannel().accessGranted.listen(seen.add);
      await pumpEventQueue();
      expect(seen, [false]);

      isGranted = true;
      for (final state in [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        binding.handleAppLifecycleStateChanged(state);
      }
      await pumpEventQueue();
      expect(seen, [false, true]);

      await listener.cancel();
      binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await pumpEventQueue();
      expect(asked, 2);
    });

    test(
      'a notification is deleted only when the next one is asked for',
      () async {
        final asked = <Object?>[];
        answer((call) async {
          asked.add(call.arguments);
          if (asked.length > 2) return null;

          return {
            'id': asked.length + 6,
            'package': 'com.example.bank',
            'key': 'key',
            'text': 'paid 30',
            'postedAt': 1000,
            'isSummary': [true, null][asked.length - 1],
          };
        });
        final handled = <int>[];
        final summaries = <bool?>[];

        await for (final one in NotificationChannel().drain()) {
          await pumpEventQueue();
          handled.add(asked.length);
          summaries.add(one.isSummary);
          expect(one.postedAt, DateTime.utc(1970, 1, 1, 0, 0, 1));
        }

        expect(handled, [1, 2]);
        expect(asked, [null, 7, 8]);
        // The second one is from before it was written down.
        expect(summaries, [true, null]);
      },
    );

    test('a time that no date can have does not stop the queue', () async {
      final times = [0x7fffffffffffffff, 1000];
      answer((call) async {
        if (times.isEmpty) return null;

        return {
          'id': 1,
          'package': 'com.example.bank',
          'key': 'key',
          'text': 'paid 30',
          'postedAt': times.removeAt(0),
        };
      });

      final [far, near] = await NotificationChannel().drain().toList();

      // Later than any clock, and still a time to count with.
      expect(far.postedAt.year, greaterThan(9000));
      expect(far.postedAt.add(const Duration(days: 1)).isUtc, isTrue);
      expect(near.postedAt, DateTime.utc(1970, 1, 1, 0, 0, 1));
    });
  });
}

class _FakePhone implements Phone {
  @override
  final FakeNotificationChannel channel = FakeNotificationChannel(
    apps: const [
      AppInfo(package: 'com.example.bank', appLabel: 'Bank'),
      AppInfo(package: 'com.example.maps', appLabel: 'Maps'),
    ],
  );

  @override
  String get package => 'com.example.shop';

  @override
  Future<void> post(
    String tag, {
    required String title,
    required String text,
  }) async => channel.post(
    RawNotification(
      package: package,
      key: '0|$package|$tag',
      text: '$title\n$text',
      postedAt: DateTime.now().toUtc(),
      isSummary: false,
    ),
  );

  @override
  Future<void> setAccess({required bool isGranted}) async =>
      channel.setAccess(isGranted: isGranted);

  @override
  Future<void> settle() async {}
}
