@Tags(['harness'])
library;

import 'dart:math';

import 'package:http/http.dart' as http;
import 'package:test/test.dart';
import 'package:vektor_app/src/local/user_data.dart';
import 'package:vektor_core/vektor_core.dart';

import '../support/capture_harness.dart';

/// What the app shows before the answer of the server is what the server says
/// then (D-2).
void main() {
  late CaptureHarness phone;
  late String card;
  late DateTime start;
  setUp(() async {
    phone = await CaptureHarness.start();
    await phone.choose();
    card = await phone.card;
    start = DateTime.now().toUtc();
  });

  UserData data() => phone.session.data;
  final key = 'a' * 64;

  RecordNotification caught(
    int minor, {
    bool isHold = false,
    String? key,
    DateTime? at,
    int? balance,
    BalanceKind kind = BalanceKind.available,
  }) => RecordNotification(
    data().newCommandId(),
    sourceRef: data().newCommandId().value,
    notificationKey: key ?? 'a' * 64,
    package: bank,
    postedAt: at ?? DateTime.now().toUtc(),
    parsed: ParsedNotification(
      amount: Money(-minor, eur),
      isHold: isHold,
      balance: balance == null ? null : Money(balance, eur),
      balanceKind: kind,
    ),
  );

  RecordTransaction entered(int minor) => RecordTransaction(
    data().newCommandId(),
    accountId: card,
    amount: Money(-minor, eur),
    occurredAt: DateTime.now().toUtc(),
    intent: EntryIntent.everyday,
  );

  /// Commands go out only until [count] of them have gone.
  void allow(int count) {
    var left = count;
    phone.client.before = (request) async {
      if (request.url.path == '/v1/commands' && left-- <= 0) {
        throw http.ClientException('offline');
      }
    };
  }

  /// The numbers of the feed from now on, without those that repeat.
  Future<List<int>> follow() async {
    final shown = <int>[];
    final subscription = data().feed.listen((feed) {
      final minor = feed.view!.canSpend.untilPayout.minor;
      if (shown.lastOrNull != minor) shown.add(minor);
    });
    addTearDown(subscription.cancel);
    await until(() async => shown.isNotEmpty);

    return shown;
  }

  /// The database has done everything that it was asked for before this.
  Future<void> read() async {
    await phone.db.countUnsent();
    await pumpEventQueue();
  }

  /// Any change ends the pause before the next try.
  Future<void> settle() async {
    phone.client
      ..before = null
      ..losesAnswer = null;
    await phone.other.command(
      UpdateSettings(data().newCommandId(), language: Language.en),
    );
    await phone.settled();
    await read();
  }

  for (
    var seed = 1;
    seed <= const int.fromEnvironment('SEEDS', defaultValue: 12);
    seed++
  ) {
    test('holds, postings, lost answers and a part that is sent '
        '(seed $seed)', () async {
      final random = Random(seed);
      final log = <String>[];
      var balances = 0;

      Command next() {
        final minor = (random.nextInt(2) + 1) * 3000;
        final isHold = random.nextBool();
        final isOther = random.nextInt(4) == 0;
        // Some postings come late. A hold and a balance do not: see below.
        final since = DateTime.now().toUtc().difference(start);
        final at = !isHold && random.nextInt(4) == 0
            ? start.add(since * random.nextDouble())
            : DateTime.now().toUtc();

        switch (random.nextInt(8)) {
          case 0:
            log.add('entry 1100');

            return entered(1100);
          case 1:
            // Never the amount of a purchase away from the last one.
            final balance = 90000 - random.nextInt(20) * 1000 + ++balances;
            final kind =
                BalanceKind.values[random.nextInt(BalanceKind.values.length)];
            log.add('$minor hold: $isHold other: $isOther = $balance $kind');

            return caught(
              minor,
              isHold: isHold,
              key: isOther ? 'b' * 64 : key,
              balance: balance,
              kind: kind,
            );
          default:
            log.add('$minor hold: $isHold other: $isOther $at');

            return caught(
              minor,
              isHold: isHold,
              key: isOther ? 'b' * 64 : key,
              at: at,
            );
        }
      }

      for (var round = 0; round < 6; round++) {
        allow(random.nextInt(3));
        final hasLoss = random.nextBool();
        phone.client.losesAnswer = (request) =>
            hasLoss &&
            request is http.Request &&
            request.body.contains('recordNotification') &&
            random.nextBool();
        log.add('-- round $round, loss: $hasLoss');
        for (var i = random.nextInt(5) + 1; i > 0; i--) {
          await data().record(next());
        }
        await read();

        final shown = await follow();
        await settle();
        start = DateTime.now().toUtc();

        expect(shown, [shown.last], reason: log.join('\n'));
      }
    });
  }

  group('is what the server says when another phone has caught', () {
    setUp(
      () => phone.other.command(
        SaveNotificationSource(
          data().newCommandId(),
          package: bank,
          appLabel: 'Bank',
          templateId: null,
          accountId: card,
          silenceDays: defaultSilenceDays,
          warningHidden: false,
        ),
      ),
    );

    /// How much each of [last] takes, all of them unsent.
    Future<List<int>> take(List<Command> last) async {
      await settle();
      // What the other phone has caught is here before the answer to this one.
      await data().submit(
        UpdateSettings(data().newCommandId(), language: Language.en),
      );
      await read();
      final shown = await follow();
      final [before] = shown;
      final taken = <int>[];
      allow(0);
      for (final command in last) {
        await data().record(command);
        await read();
        taken.add(before - shown.last);
      }
      final unsent = shown.last;
      await settle();
      expect(shown.last, unsent);

      return taken;
    }

    test('the same hold: it takes one posting', () async {
      await data().record(caught(3000, isHold: true));
      await settle();
      await phone.other.command(caught(3000, isHold: true));

      expect(await take([caught(3000), caught(3000)]), [0, 3000]);
    });

    test('the posting: the hold of this phone still takes its own', () async {
      await data().record(caught(3000, isHold: true));
      await settle();
      await phone.other.command(caught(3000));

      expect(await take([caught(3000), caught(3000)]), [0, 3000]);
    });
  });

  group('differs from the server until the answer when', () {
    /// What is shown with [last] unsent, then what the server says, both from
    /// what was shown after [first].
    Future<(int, int)> changes(
      List<Command> first,
      Command last, {
      bool isLost = false,
    }) async {
      for (final command in first) {
        await data().record(command);
      }
      await settle();
      final shown = await follow();
      final [before] = shown;
      allow(isLost ? 1 : 0);
      phone.client.losesAnswer = (request) =>
          isLost && request.url.path == '/v1/commands';

      await data().record(last);
      if (isLost) {
        await until(() async => (await data().transactions.first).isNotEmpty);
      }
      await read();
      final unsent = shown.last;
      await settle();

      return (unsent - before, shown.last - before);
    }

    test('the same purchase was entered by hand', () async {
      expect(await changes([entered(3000)], caught(3000)), (-3000, 0));
    });

    test('the answer to an entry by hand is lost', () async {
      expect(await changes([], entered(3000), isLost: true), (-6000, -3000));
    });

    test('a hold comes after its posting is sent', () async {
      final at = DateTime.now().toUtc();

      expect(
        await changes([caught(3000)], caught(3000, isHold: true, at: at)),
        (-3000, 0),
      );
    });

    test('a balance comes after a later purchase is sent', () async {
      final at = DateTime.now().toUtc();

      expect(
        await changes([caught(3000)], caught(6000, at: at, balance: 90000)),
        (-7000, -10000),
      );
    });
  });
}
