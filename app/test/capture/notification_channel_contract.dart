import 'package:flutter_test/flutter_test.dart';
import 'package:vektor_app/testing.dart';

/// The phone around a [NotificationChannel].
abstract interface class Phone {
  NotificationChannel get channel;

  /// The app whose notifications [post] shows.
  String get package;

  /// Shows a notification of the [package], or updates the one with this [tag].
  Future<void> post(String tag, {required String title, required String text});

  /// Without coming back to the app.
  Future<void> setAccess({required bool isGranted});

  /// Until the inbox has what was posted. Takes nothing out.
  Future<void> settle();
}

/// What `FakeNotificationChannel` and the Android side have in common.
final Map<String, Future<void> Function(Phone phone)>
notificationChannelContract = {
  'nothing is caught before an app is chosen': (phone) async {
    await phone.setAccess(isGranted: true);
    await phone.post('one', title: 'Bank', text: 'paid_30');
    await phone.settle();

    await phone.channel.setWatchedPackages([phone.package]);

    expect(await _drain(phone), isEmpty);
  },
  'the notifications of other apps are not caught': (phone) async {
    await phone.setAccess(isGranted: true);
    await phone.channel.setWatchedPackages(['com.example.bank']);

    await phone.post('one', title: 'Bank', text: 'paid_30');
    await phone.settle();

    expect(await _drain(phone), isEmpty);
  },
  'a notification of a chosen app comes as it was, once': (phone) async {
    await phone.setAccess(isGranted: true);
    await phone.channel.setWatchedPackages([phone.package]);
    final before = DateTime.now();

    await phone.post('one', title: 'Bank', text: 'paid_30');
    await phone.settle();

    final [caught] = await phone.channel.drain().toList();
    expect(caught.package, phone.package);
    expect(caught.text, 'Bank\npaid_30');
    expect(caught.key, contains('one'));
    expect(caught.postedAt.isUtc, isTrue);
    expect(
      caught.postedAt.difference(before).abs(),
      lessThan(const Duration(minutes: 1)),
    );
    expect(await _drain(phone), isEmpty);
  },
  'every update of a notification comes, in order, with one key':
      (phone) async {
        await phone.setAccess(isGranted: true);
        await phone.channel.setWatchedPackages([phone.package]);

        for (final text in ['paid_30', 'paid_31', 'paid_32']) {
          await phone.post('one', title: 'Bank', text: text);
        }
        await phone.post('two', title: 'Bank', text: 'paid_5');
        await phone.settle();

        final caught = await phone.channel.drain().toList();
        expect(
          [for (final one in caught) one.text],
          ['Bank\npaid_30', 'Bank\npaid_31', 'Bank\npaid_32', 'Bank\npaid_5'],
        );
        expect({for (final one in caught.take(3)) one.key}, hasLength(1));
        expect(caught.last.key, isNot(caught.first.key));
      },
  'what was being handled when the reader stopped comes again': (phone) async {
    await phone.setAccess(isGranted: true);
    await phone.channel.setWatchedPackages([phone.package]);
    for (final tag in ['one', 'two', 'three']) {
      await phone.post(tag, title: 'Bank', text: tag);
    }
    await phone.settle();
    final handled = <String>[];

    await for (final one in phone.channel.drain()) {
      if (one.text == 'Bank\ntwo') break;

      handled.add(one.text);
    }

    expect(handled, ['Bank\none']);
    expect(await _drain(phone), ['Bank\ntwo', 'Bank\nthree']);
  },
  'an app that is not chosen any more leaves nothing': (phone) async {
    await phone.setAccess(isGranted: true);
    await phone.channel.setWatchedPackages([phone.package]);
    await phone.post('one', title: 'Bank', text: 'paid_30');
    await phone.settle();

    await phone.channel.setWatchedPackages([]);
    await phone.post('two', title: 'Bank', text: 'paid_5');
    await phone.settle();
    await phone.channel.setWatchedPackages([phone.package]);

    expect(await _drain(phone), isEmpty);
  },
  'the same choice again keeps what was caught': (phone) async {
    await phone.setAccess(isGranted: true);
    await phone.channel.setWatchedPackages([phone.package]);
    await phone.post('one', title: 'Bank', text: 'paid_30');
    await phone.settle();

    await phone.channel.setWatchedPackages([phone.package, 'com.example.bank']);

    expect(await _drain(phone), ['Bank\npaid_30']);
  },
  'what is cleared does not come, what is posted after it does': (phone) async {
    await phone.setAccess(isGranted: true);
    await phone.channel.setWatchedPackages([phone.package]);
    await phone.post('one', title: 'Bank', text: 'paid_30');
    await phone.settle();

    await phone.channel.clear();
    expect(await _drain(phone), isEmpty);

    await phone.post('two', title: 'Bank', text: 'paid_5');
    await phone.settle();
    expect(await _drain(phone), ['Bank\npaid_5']);
  },
  'the access is what the user has set': (phone) async {
    expect(await phone.channel.isAccessGranted(), isFalse);
    expect(await phone.channel.accessGranted.first, isFalse);

    await phone.setAccess(isGranted: true);

    expect(await phone.channel.isAccessGranted(), isTrue);
    expect(await phone.channel.accessGranted.first, isTrue);
  },
  'only what a chosen app shows is counted, with the access': (phone) async {
    await phone.channel.setWatchedPackages([phone.package]);
    await phone.post('one', title: 'Bank', text: 'paid_30');
    expect(await phone.channel.countShown(), isEmpty);

    await phone.setAccess(isGranted: true);
    await phone.post('one', title: 'Bank', text: 'paid_31');
    await phone.settle();
    await phone.channel.setWatchedPackages(['com.example.bank']);
    expect(await phone.channel.countShown(), isEmpty);

    await phone.channel.setWatchedPackages([phone.package]);
    expect(await phone.channel.shownCounts.first, {phone.package: 1});

    await phone.post('two', title: 'Bank', text: 'paid_32');
    await phone.settle();
    // Android 16 adds a summary of its own to them.
    expect((await phone.channel.countShown())[phone.package], anyOf(2, 3));
  },
  'the apps come by name, without this one': (phone) async {
    final apps = await phone.channel.listApps();
    final labels = [for (final app in apps) app.appLabel.toLowerCase()];

    expect(labels, isNotEmpty);
    expect(labels, [...labels]..sort());
    expect({for (final app in apps) app.package}, hasLength(apps.length));
    expect([
      for (final app in apps) app.package,
    ], isNot(contains('app.vektor')));
  },
  'the silence config is taken': (phone) => phone.channel.setSilenceConfig(
    SilenceConfig(
      language: 'en',
      items: [
        SilenceItem(
          package: phone.package,
          appLabel: 'Bank',
          silenceDays: 3,
          chosenAt: DateTime.utc(2026, 12, 25),
          warningHidden: false,
        ),
      ],
    ),
  ),
};

Future<List<String>> _drain(Phone phone) async => [
  await for (final one in phone.channel.drain()) one.text,
];
