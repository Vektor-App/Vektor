@Tags(['harness'])
library;

import 'dart:async';
import 'dart:convert';
import 'dart:ui';

import 'package:http/http.dart' as http;
import 'package:test/test.dart';
import 'package:vektor_app/src/capture/notification_ingest.dart';
import 'package:vektor_app/src/local/auth.dart';
import 'package:vektor_app/src/local/server_url.dart';
import 'package:vektor_app/src/local/user_data.dart';
import 'package:vektor_app/src/parse/parse_runner.dart';
import 'package:vektor_core/vektor_core.dart';

import '../support/capture_harness.dart';

const _minute = Duration(minutes: 1);

void main() {
  late CaptureHarness phone;
  setUp(() async => phone = await CaptureHarness.start());

  test('S-1e: a repeated notification is one transaction', () async {
    await phone.choose();
    phone.post(purchase);
    phone.startCapture();
    await phone.settled();
    // Again while it runs, and after a restart of the phone.
    phone.post(purchase);
    await phone.settled();
    await phone.stopCapture();
    phone.post(purchase);
    phone.startCapture();
    await phone.settled();
    expect(await phone.amounts(), [-2360]);

    // The bank uses the key again.
    phone.post(purchase, ago: _minute * 4);
    await phone.settled();

    expect(await phone.amounts(), [-2360, -2360]);
    expect(await phone.itemStatuses(), isEmpty);
  });

  test('S-25b: AC-133: of an account in the second currency it is recorded '
      'also while the module is off', () async {
    final czk = currencies['CZK']!;
    final text = purchase.replaceAll('EUR', 'CZK');
    CommandId id() => CommandId.random(SecureRandomSource());
    final data = phone.session.data;
    await phone.choose(sample: text);
    await data.submit(
      UpdateSettings(
        id(),
        secondCurrency: czk,
        module: (module: Module.secondCurrency, isOn: true),
      ),
    );
    await data.submit(
      CreateAccount(
        id(),
        name: 'Crowns',
        type: AccountType.everyday,
        currencyRole: CurrencyRole.second,
        balance: Money(100000, czk),
      ),
    );
    await until(() async => (await data.accounts.first).length == 2);
    final crowns = (await data.accounts.first).firstWhere(
      (account) => !account.isPrimary,
    );
    await data.submit(
      SaveNotificationSource(
        id(),
        package: bank,
        appLabel: 'Bank',
        templateId: await phone.templateId,
        accountId: crowns.id,
        silenceDays: 7,
        warningHidden: false,
      ),
    );
    await data.submit(
      UpdateSettings(
        id(),
        module: (module: Module.secondCurrency, isOn: false),
      ),
    );
    await until(() async => (await data.accounts.first).length == 1);

    phone.post(text);
    phone.startCapture();
    await phone.settled();

    final row = (await phone.serverRows('transactions')).single;
    expect((row['account_id'], row['amount']), (crowns.id, -2360));
    expect(await phone.itemStatuses(), isEmpty);
  });

  test('caught offline, it is sent once with the connection', () async {
    await phone.choose();
    phone.client.isOnline = false;
    phone.post(purchase);
    phone.startCapture();
    await until(() async => phone.channel.isEmpty);
    phone.post(purchase, ago: _minute);
    await until(() async => phone.channel.isEmpty);
    // The system kills the process.
    await phone.stopCapture();
    expect(await phone.db.countUnsent(), 2);
    expect(await phone.amounts(), isEmpty);

    phone.client.isOnline = true;
    phone.startCapture();
    await phone.settled();

    expect(await phone.amounts(), [-2360, -2360]);
    expect(phone.client.notifications, hasLength(2));
  });

  test('S-1h: a text is kept for 90 days, its transaction longer', () async {
    await phone.choose();
    phone.post(purchase, ago: _minute);
    phone.startCapture();
    await phone.settled();
    await phone.stopCapture();
    final data = phone.session.data;

    // An hour less and then more: the clocks can be changed in between.
    phone.clock.advance(const Duration(days: 89, hours: 23));
    await data.purgeOriginals();
    expect((await data.originals()).single.text, purchase);
    final report = await phone.ingest.rerun(
      CaptureHarness.templateOf(purchase),
    );
    expect(report.known, 1);

    phone.clock.advance(const Duration(days: 1, hours: 1));
    // Not shown also before it is deleted.
    expect(await data.originals(), isEmpty);
    expect(await phone.db.select(phone.db.originalNotifications).get(), [
      anything,
    ]);
    phone.startCapture();
    await until(
      () async =>
          (await phone.db.select(phone.db.originalNotifications).get()).isEmpty,
    );
    expect(await phone.amounts(), [-2360]);
  });

  test('entered by hand and caught, it is one after the answer', () async {
    await phone.choose();
    final data = phone.session.data;
    await data.record(
      RecordTransaction(
        data.newCommandId(),
        accountId: await phone.card,
        amount: Money(-2360, eur),
        occurredAt: phone.now.subtract(_minute),
        intent: EntryIntent.everyday,
      ),
    );
    phone.post(purchase);
    phone.startCapture();
    await phone.settled();

    // Both came, one is shown.
    expect(await phone.amounts(), [-2360, -2360]);
    final item = (await data.duplicates.firstWhere((items) => items.isNotEmpty))
        .single;
    expect(item.isWaiting, isTrue);
    expect((await data.transactions.first).map((row) => row.id), [
      item.firstId,
    ]);

    await data.submit(
      ResolveDuplicate(
        data.newCommandId(),
        reviewItemId: item.id,
        decision: DuplicateDecision.merge,
      ),
    );

    final only = (await data.transactions.first).single;
    expect((only.id, only.minor), (item.firstId, -2360));
  });

  test('S-18c: without the template the next one is unrecognized', () async {
    await phone.choose();
    phone.post(purchase);
    phone.startCapture();
    await phone.settled();

    final data = phone.session.data;
    await data.submit(
      DeleteTemplate(data.newCommandId(), templateId: await phone.templateId),
    );
    phone.post(purchase, ago: _minute);
    await phone.settled();

    expect(await phone.amounts(), [-2360]);
    expect(await phone.itemStatuses(), ['waiting']);
  });

  group('S-18d: a re-run with the corrected template', () {
    const other = 'Shopping 45.00 EUR at SPICE HOUSE';
    late UserData data;

    /// Reads [purchase] and [other].
    NotificationTemplate corrected() {
      final template = CaptureHarness.templateOf(purchase);

      return Template.fromJson({
        ...template.toJson(),
        'knownWords': ['shopping'],
        'expenseIf': 'purchase|shopping',
      }) as NotificationTemplate;
    }

    setUp(() async {
      await phone.choose();
      phone.post(purchase);
      phone.post(other, ago: _minute * 4);
      phone.startCapture();
      await phone.settled();
      data = phone.session.data;
      expect(await phone.amounts(), [-2360]);
      expect(await phone.itemStatuses(), ['waiting']);
    });

    test('records only what has no transaction', () async {
      final report = await phone.ingest.rerun(corrected());

      expect(await phone.amounts(), [-2360, -4500]);
      expect(await phone.itemStatuses(), ['resolved']);
      expect(
        (report.recorded, report.leftReview, report.known, report.waiting),
        (1, 1, 1, 0),
      );

      final again = await phone.ingest.rerun(corrected());
      expect((again.recorded, again.known), (0, 2));
      expect(await phone.amounts(), [-2360, -4500]);
    });

    test('a manual entry instead of it stays, both are there', () async {
      final item = (await phone.serverRows('review_items')).single;
      await data.record(
        RecordTransaction(
          data.newCommandId(),
          accountId: await phone.card,
          amount: Money(-4500, eur),
          occurredAt: phone.now.subtract(_minute * 3),
          intent: EntryIntent.everyday,
          replacesReviewItemId: item['id']! as String,
        ),
      );
      await phone.settled();
      expect(await phone.itemStatuses(), ['reviewed']);

      await phone.ingest.rerun(corrected());

      // Neither is lost: the user is asked whether they are one.
      expect(await phone.amounts(), [-2360, -4500, -4500]);
      expect(
        [
          for (final row in await phone.serverRows('review_items'))
            (row['kind'], row['status']),
        ],
        unorderedEquals([
          ('unrecognized', 'reviewed'),
          ('duplicate', 'waiting'),
        ]),
      );
    });

    test('a dismissed one does not come back', () async {
      final item = (await phone.serverRows('review_items')).single;
      await data.submit(
        DismissUnrecognized(
          data.newCommandId(),
          reviewItemId: item['id']! as String,
        ),
      );
      final report = await phone.ingest.rerun(corrected());

      expect((report.recorded, report.dismissed), (0, 1));
      expect(await phone.amounts(), [-2360]);
      expect(await phone.itemStatuses(), ['dismissed']);
    });

    test('without a connection it is sent later, once', () async {
      phone.client.isOnline = false;
      // The poll that waits now is not cut.
      await phone.session.engine.stop();
      phone.app.resume();

      final report = await phone.ingest.rerun(corrected());
      expect((report.recorded, report.waiting), (1, 1));
      final again = await phone.ingest.rerun(corrected());
      expect((again.recorded, again.known), (0, 2));

      phone.client.isOnline = true;
      await phone.settled();
      expect(await phone.amounts(), [-2360, -4500]);
    });

    test('of an app that is not chosen any more says so', () async {
      await data.submit(
        DeleteNotificationSource(data.newCommandId(), package: bank),
      );

      await expectLater(
        phone.ingest.rerun(corrected()),
        throwsA(
          isA<RerunRefused>().having(
            (refused) => refused.reason,
            'reason',
            RerunRefusal.notChosen,
          ),
        ),
      );
    });
  });

  test('S-1i: no text of a notification leaves the device', () async {
    // The last ones are of no dictionary, neither of the banks nor of ours.
    const words = [
      'Grocery',
      'SPICE',
      'Shopping',
      'unusual',
      '976.40',
      'Zanzibar',
      'Quokka',
    ];
    const sample = 'Quokka purchase 23.60 EUR at Grocery Store. Zanzibar';
    await phone.choose();
    phone.post(purchase);
    phone.post('Shopping 45.00 EUR at SPICE HOUSE', ago: _minute * 4);
    phone.post('An unusual text', ago: _minute * 3);
    phone.startCapture();
    await phone.settled();
    final data = phone.session.data;
    await data.saveTemplate(
      SaveTemplate(
        data.newCommandId(),
        templateId: await phone.templateId,
        template: CaptureHarness.templateOf(sample),
      ),
      [sample],
    );
    await phone.ingest.rerun(CaptureHarness.templateOf(purchase));

    // What was recognized is sent: an amount, a shop and a balance.
    final [recognized, ...others] = phone.client.notifications;
    expect(recognized['parsed'], {
      'amount': {'minor': -2360, 'currency': 'EUR'},
      'isHold': false,
      'merchant': 'Grocery Store',
      'balance': {'minor': 97640, 'currency': 'EUR'},
      'balanceKind': 'available',
    });
    expect(
      recognized.keys,
      unorderedEquals([
        'sourceRef',
        'notificationKey',
        'package',
        'postedAt',
        'parsed',
      ]),
    );
    expect(others, hasLength(2));
    for (final other in others) {
      expect(other['parsed'], isNull);
    }

    // Nothing else is left out: not a header, not an address.
    final rest = [
      for (final request in phone.client.sent)
        if (request.body.contains('"parsed":{'))
          '${SentRequest.withoutMerchant(request)}'
        else
          '$request',
    ].join('\n');
    expect(rest, contains('Bearer '));
    expect(rest, contains('"type":"saveTemplate"'));
    final items =
        '${await phone.serverRows('review_items')}'
        '${await phone.serverRows('templates')}';
    for (final word in words) {
      expect(rest, isNot(contains(word)), reason: word);
      expect(items, isNot(contains(word)), reason: word);
    }
    // Neither its key: that can have a name in it.
    expect('${phone.client.sent}', isNot(contains('"one"')));
  });

  test('test_code_flagged_notification_not_stored', () async {
    const code = 'Your code is 482913 for 23.60 EUR at Grocery Store';
    // With the words of the template too, and before there is one.
    await phone.choose(skipIf: 'secret');
    phone.post(code);
    phone.post('secret offer 5.00 EUR', ago: _minute * 4);
    phone.post(purchase, ago: _minute * 3);
    phone.startCapture();
    await phone.settled();
    final data = phone.session.data;
    await data.submit(
      DeleteTemplate(data.newCommandId(), templateId: await phone.templateId),
    );
    phone.post(code, ago: _minute);
    await phone.settled();
    await phone.stopCapture();

    expect([for (final one in await data.originals()) one.text], [purchase]);
    expect(phone.client.notifications, hasLength(1));
    // Again after a restart of the phone: that is not another one.
    phone.post(code, ago: _minute);
    phone.startCapture();
    await phone.settled();
    await phone.stopCapture();

    // Not without a word: how many of the app, and on which day.
    expect(await data.droppedCounts.first, {bank: 3});
    expect('${phone.client.sent}', isNot(contains('ropped')));
    for (final file in phone.storage.databases) {
      expect(latin1.decode(file.readAsBytesSync()), isNot(contains('482913')));
    }
  });

  test('a code is not stored when the template takes too long', () async {
    await phone.choose();
    // It does not even get to the template.
    phone.parser.before = () async => throw const ParseTimeout();
    phone.post('Your code is 482913 for 23.60 EUR');
    phone.startCapture();
    await phone.settled();
    await phone.stopCapture();

    expect(await phone.session.data.originals(), isEmpty);
    expect(await phone.itemStatuses(), isEmpty);
  });

  test('one that cannot be read does not stop the queue', () async {
    await phone.choose();
    // The reader takes too long, then it fails in a way that nobody knows.
    final errors = <Object>[const ParseTimeout(), StateError('unknown')];
    phone.parser.before = () async {
      if (errors.isNotEmpty) throw errors.removeAt(0);
    };
    phone.post(purchase, ago: _minute * 7);
    phone.post(purchase, ago: _minute * 6);
    phone.post(purchase);
    phone.startCapture();
    await phone.settled();

    expect(errors, isEmpty);
    expect(await phone.amounts(), [-2360]);
    expect(await phone.itemStatuses(), ['waiting', 'waiting']);
  });

  test('one from the far future is recorded once, also when it comes '
      'again', () async {
    await phone.choose();
    void postFar() => phone.post(
      purchase,
      ago: const Duration(days: -365 * 5000),
      key: 'far',
    );
    postFar();
    phone.startCapture();
    await phone.settled();
    await phone.stopCapture();

    // The old texts are deleted in between, and this one is from today.
    phone.clock.advance(const Duration(days: 80));
    postFar();
    phone.startCapture();
    await phone.settled();
    await phone.stopCapture();
    expect(phone.client.notifications, hasLength(1));
    final saved = (await phone.session.data.originals()).single;
    expect(saved.postedAt.isAfter(phone.now), isFalse);

    phone.clock.advance(const Duration(days: 11));
    await phone.session.data.purgeOriginals();
    expect(
      await phone.db.select(phone.db.originalNotifications).get(),
      isEmpty,
    );
  });

  test('waits in the inbox while the data is not loaded yet', () async {
    await phone.choose();
    await phone.app.signOut(confirmedUnsent: true);
    phone.client.before = (request) async {
      if (request.url.path == '/v1/sync') throw http.ClientException('offline');
    };
    await phone.app.signIn(
      serverUrl: ServerUrl.parse(CaptureHarness.server),
      login: phone.login,
      password: CaptureHarness.password,
      deviceName: 'Phone',
    );
    phone.post(purchase);

    // It is not known yet whether the user has chosen the app.
    await phone.ingest.drainOnce();
    expect(phone.channel.isEmpty, isFalse);

    phone.client.before = null;
    await until(() async => phone.session.data.isLoaded);
    await phone.ingest.drainOnce();
    await phone.settled();
    expect(await phone.amounts(), [-2360]);
  });

  test('a shop with a longer name is another payment', () async {
    await phone.choose();
    phone.post('Purchase 23.60 EUR at Shop', key: 'one');
    phone.post('Purchase 23.60 EUR at Shopville', key: 'two');
    phone.startCapture();
    await phone.settled();

    expect(await phone.amounts(), [-2360, -2360]);
    expect(await phone.itemStatuses(), isEmpty);
  });

  test('two equal purchases are two, however close', () async {
    await phone.choose();
    phone.post('Card\n$purchase', key: 'one');
    phone.post('Card\n$purchase', key: 'two');
    phone.startCapture();
    await phone.settled();

    expect(await phone.amounts(), [-2360, -2360]);
    expect(await phone.itemStatuses(), isEmpty);
  });

  test('a bank that shows only summaries has every purchase', () async {
    await phone.choose();
    phone.post(purchase, key: 'one', isSummary: true);
    phone.post(purchase, key: 'two', isSummary: true);
    phone.startCapture();
    await phone.settled();

    expect(await phone.amounts(), [-2360, -2360]);
    expect(await phone.itemStatuses(), isEmpty);
  });

  test('the summary of a group next to its notification is not a second '
      'payment', () async {
    await phone.choose();
    phone.post('Card\n$purchase', key: 'summary', isSummary: true);
    phone.post(
      'Payment\n$purchase',
      key: 'child',
      ago: const Duration(minutes: 4, seconds: 58),
    );
    phone.startCapture();
    await phone.settled();

    expect(await phone.amounts(), [-2360]);
    // It can also be another purchase, so the user decides.
    expect(await phone.itemStatuses(), ['waiting']);
    await phone.ingest.rerun(CaptureHarness.templateOf(purchase));
    expect(await phone.amounts(), [-2360]);
  });

  test('a summary stands for one of two equal purchases', () async {
    await phone.choose();
    phone.post(purchase, key: 'summary', isSummary: true);
    phone.post(purchase, key: 'one');
    phone.post(purchase, key: 'two');
    phone.startCapture();
    await phone.settled();

    expect(await phone.amounts(), [-2360, -2360]);
    expect(await phone.itemStatuses(), ['waiting']);
    await phone.ingest.rerun(CaptureHarness.templateOf(purchase));
    expect(await phone.amounts(), [-2360, -2360]);
  });

  for (final isSummaryFirst in [true, false]) {
    test('a summary of one line with the title in it is not a second payment '
        '(first: $isSummaryFirst)', () async {
      await phone.choose();
      final texts = [
        ('summary', 'Payment: $purchase'),
        ('child', 'Payment\n$purchase'),
      ];
      for (final (key, text) in isSummaryFirst ? texts : texts.reversed) {
        phone.post(text, key: key, isSummary: key == 'summary');
      }
      phone.startCapture();
      await phone.settled();

      expect(await phone.amounts(), [-2360]);
      expect(await phone.itemStatuses(), ['waiting']);
    });
  }

  for (final isSummary in [true, false, null]) {
    test('one that was caught before the update can be a summary, the user '
        'decides (the other one: $isSummary)', () async {
      await phone.choose();
      phone.post(purchase, key: 'old', isSummary: null);
      phone.post(purchase, key: 'new', isSummary: isSummary);
      phone.startCapture();
      await phone.settled();

      expect(await phone.amounts(), [-2360]);
      expect(await phone.itemStatuses(), ['waiting']);
    });
  }

  group('while the user signs out', () {
    test('nothing is sent until the answer, then everything', () async {
      await phone.choose();
      phone.client.isOnline = false;
      phone.startCapture();
      final parsing = Completer<void>();
      final parsed = Completer<void>();
      phone.parser.before = () {
        parsing.complete();
        phone.parser.before = null;

        return parsed.future;
      };
      phone.post(purchase);
      await parsing.future;

      final left = phone.app.signOut(confirmedUnsent: false);
      await until(() async => phone.app.state is SigningOut);
      parsed.complete();
      await left;
      // The first one was being saved.
      expect((phone.app.state as SignOutStopped).count, 1);

      phone.client.isOnline = true;
      phone.post(purchase, ago: _minute);
      // Time enough for a capture that would not wait.
      final asked = phone.client.sent.length;
      expect(await phone.amounts(), isEmpty);
      expect(await phone.amounts(), isEmpty);
      expect(phone.client.sent, hasLength(asked));
      expect(phone.channel.isEmpty, isFalse);

      phone.app.staySignedIn();
      await phone.settled();
      expect(await phone.amounts(), [-2360, -2360]);
    });

    test('nothing is opened, saved or sent', () async {
      await phone.choose();
      phone.post(purchase);
      phone.startCapture();
      await phone.settled();
      final sent = phone.client.commands.length;
      final leaving = Completer<void>();
      phone.client.before = (request) async {
        if (!request.url.path.endsWith('logout')) return;

        phone.post(purchase, ago: _minute);
        // The capture looks at it now, or never.
        expect(await phone.amounts(), [-2360]);
        leaving.complete();
      };

      await phone.app.signOut(confirmedUnsent: true);
      expect(leaving.isCompleted, isTrue);
      phone.post(purchase, ago: _minute * 2);
      expect(await phone.amounts(), [-2360]);

      expect(phone.app.state, isA<SignedOut>());
      expect(phone.storage.databases, isEmpty);
      expect(phone.client.commands, hasLength(sent));
      // The capture has found nobody signed in.
      expect(phone.channel.isEmpty, isTrue);
      expect(phone.channel.watchedPackages, isEmpty);

      // What nobody has taken can be of another user than the next one.
      await phone.channel.setWatchedPackages([bank]);
      phone.post(purchase, ago: _minute * 3);
      expect(phone.channel.isEmpty, isFalse);
      await phone.signInOnPhone();
      expect(phone.channel.isEmpty, isTrue);
      expect(await phone.amounts(), [-2360]);
    });

    test(
      'S-2k: ended by another device, the capture deletes the data',
      () async {
        await phone.choose();
        phone.post(purchase);
        phone.startCapture();
        await phone.settled();
        await phone.stopCapture();
        // The app is not on the screen.
        phone.app.pause();
        final sessions = await phone.serverRows('sessions');
        await phone.other.command(
          TerminateSession(
            phone.session.data.newCommandId(),
            sessionId:
                sessions.firstWhere(
                      (row) => row['device_id'] == phone.storage.deviceId,
                    )['id']!
                    as String,
          ),
        );

        phone.post(purchase, ago: _minute);
        phone.startCapture();
        await until(() async => phone.storage.databases.isEmpty);
        await phone.stopCapture();

        expect(await phone.amounts(), [-2360]);
        expect(phone.storage.keyring, isEmpty);
        // Nothing is read until somebody signs in.
        expect(phone.channel.watchedPackages, isEmpty);
        expect(phone.channel.silenceConfig!.items, isEmpty);
        phone.app.resume();
        await until(() async => phone.app.state is SignedOut);
      },
    );

    group('that is over', () {
      setUp(() async {
        await phone.choose();
        await phone.app.signOut(confirmedUnsent: true);
        // The process has died before the last step: the app is still read.
        expect(phone.channel.watchedPackages, [bank]);
        phone.post(purchase);
        expect(phone.channel.isEmpty, isFalse);
      });

      test('the next start of the capture deletes what was caught', () async {
        phone.startCapture();
        await until(() async => phone.channel.watchedPackages.isEmpty);

        expect(phone.channel.isEmpty, isTrue);
        expect(phone.channel.silenceConfig!.items, isEmpty);
        expect(await phone.amounts(), isEmpty);
      });

      test('the apps of the next user are read', () async {
        final opened = Completer<void>();
        final goOn = Completer<void>();
        phone.storage.beforeOpened = () {
          phone.storage.beforeOpened = null;
          opened.complete();

          return goOn.future;
        };
        phone.startCapture();
        // It has found nobody signed in.
        await opened.future;

        var isDone = false;
        final signedIn = phone.signInOnPhone().then((_) async {
          await phone.channel.setWatchedPackages([bank]);
          isDone = true;
        });
        // It waits for the capture, or does not.
        await until(
          () async =>
              isDone ||
              IsolateNameServer.lookupPortByName('vektor_capture/paused') !=
                  null,
        );
        // The capture has got the question.
        await phone.amounts();
        goOn.complete();
        await signedIn;
        await phone.stopCapture();

        expect(phone.channel.watchedPackages, [bank]);
      });
    });

    test('a token that the keyring does not give deletes nothing', () async {
      phone.storage.removeKeyring();
      phone.post(purchase);
      final opened = Completer<void>();
      phone.storage.beforeOpened = () async => opened.complete();
      phone.startCapture();
      await opened.future;
      await phone.stopCapture();

      expect(phone.channel.watchedPackages, [bank]);
      expect(phone.channel.isEmpty, isFalse);
    });
  });
}
