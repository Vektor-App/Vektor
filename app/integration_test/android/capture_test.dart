import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:patrol/patrol.dart';
import 'package:vektor_app/src/app_icon/android_app_icon.dart';
import 'package:vektor_app/src/local/auth.dart';
import 'package:vektor_app/src/local/user_data.dart';
import 'package:vektor_app/src/parse/template_draft.dart';
import 'package:vektor_app/src/ui/app_scope.dart';
import 'package:vektor_app/src/ui/feed/can_spend_block.dart';
import 'package:vektor_app/src/ui/palettes.dart';
import 'package:vektor_core/vektor_core.dart';
import 'package:vektor_sync/vektor_sync.dart';

import '../desktop/support.dart';
import 'support.dart';

/// The app of `tool/notification_poster`.
const _bank = 'app.vektor.poster';
const _shell = 'com.android.shell';
const _bankName = 'Test bank';
const _title = 'Card payment';
const _purchase = 'Purchase 30.00 EUR at Grocery Store';

void main() {
  patrolTest('S-1d a text that the template does not know waits with its text '
      'on this phone only, a hidden one leaves nothing', ($) async {
    final phone = await _Phone.start($.tester);
    await phone.readBank();
    const text = 'Your new card is ready in the branch on Main Street';

    await _show('', id: 1, isHidden: true);
    await _show(text, id: 2);
    await phone.tap('1 thing to review');
    await waitFor($.tester, find.text('Unrecognized notification'));
    await waitFor($.tester, find.textContaining(text));

    expect(find.text('Unrecognized notification'), findsOneWidget);
    expect(find.text('The text is only on this device.'), findsOneWidget);
    await phone.waitForItems(1);
    expect(await phone.serverRows('transactions'), isEmpty);
    expect(await phone.everythingOnServer(), isNot(contains('Main Street')));
    expect(await phone.originals(), [contains(text)]);
  });

  patrolTest('S-1k an app that is not chosen leaves nothing', ($) async {
    final phone = await _Phone.start($.tester);
    await phone.readShell();

    await _show(_purchase);
    // It comes after the other one.
    await ask('post fence Shell fence');
    await waitFor($.tester, find.text('1 thing to review'));

    await phone.waitForItems(1);
    expect(await phone.originals(), [contains('fence')]);
    expect(await phone.serverRows('transactions'), isEmpty);
  });

  patrolTest('S-1g an app that is not read any more leaves nothing, what it '
      'left before stays', ($) async {
    final phone = await _Phone.start($.tester);
    await phone.readShell();
    await phone.readBank();
    await _show(_purchase, id: 1);
    await phone.waitForTransactions([-3000]);

    await phone.openBank();
    await phone.tap('Stop reading this app');
    await phone.tap('Stop reading');
    await phone.waitForWatched([_shell]);
    await _show('Purchase 31.00 EUR at Grocery Store', id: 2);
    await _show('Your new card is ready', id: 3);
    // It comes after the others.
    await ask('post fence Shell fence');

    await phone.waitForItems(1);
    expect(
      await phone.originals(),
      unorderedEquals([contains(_purchase), contains('fence')]),
    );
    await phone.waitForTransactions([-3000]);
  });

  patrolTest(
    'a summary is not saved after its notification; when it comes first '
    'it is the purchase, and the notification waits for the user',
    ($) async {
      final phone = await _Phone.start($.tester);
      await phone.readBank();

      await _show(_purchase, id: 1, group: 'a');
      await _show(_purchase, id: 2, group: 'a', isSummary: true);
      await _show('Purchase 40.00 EUR at Cafe', id: 3);
      await phone.waitForTransactions([-3000, -4000]);
      expect(await phone.serverRows('review_items'), isEmpty);

      await _show(
        'Purchase 50.00 EUR at Bakery',
        id: 4,
        group: 'b',
        isSummary: true,
      );
      await _show('Purchase 50.00 EUR at Bakery', id: 5, group: 'b');
      await _show('Purchase 60.00 EUR at Museum', id: 6);
      await phone.waitForTransactions([-3000, -4000, -5000, -6000]);
      // The notification of the summary that came first.
      await phone.waitForItems(1);
    },
  );

  patrolTest('a one-time code is not kept, only counted', ($) async {
    final phone = await _Phone.start($.tester);
    await phone.readBank();

    await _show('Code 481920 for the purchase of 30.00 EUR', id: 1);
    await _show(_purchase, id: 2);
    await phone.waitForTransactions([-3000]);

    expect(await phone.originals(), [contains(_purchase)]);
    expect(await phone.serverRows('review_items'), isEmpty);
    expect(await phone.everythingOnServer(), isNot(contains('481920')));
    await phone.openBank();
    await waitFor($.tester, find.text('Notifications skipped in 90 days: 1'));
  });

  patrolTest('without the access nothing is read, and the app says it', (
    $,
  ) async {
    final phone = await _Phone.start($.tester);
    await phone.readBank();
    await _show(_purchase, id: 1);
    await phone.waitForTransactions([-3000]);

    await ask('access false');
    await _show('Purchase 40.00 EUR at Cafe', id: 2);
    await phone.tap('More');
    await phone.tap('Bank notifications');
    await waitFor($.tester, find.text('Bank notifications are not being read'));
    expect(find.text('not read'), findsOneWidget);
    expect(await phone.originals(), [contains(_purchase)]);
    expect(await phone.amounts(), [-3000]);

    // What came meanwhile is still shown.
    await ask('access true');
    await phone.waitForTransactions([-3000, -4000]);
  });

  patrolTest('S-2m the end of the session leaves nothing on the phone, and the '
      'next one reads again', ($) async {
    final phone = await _Phone.start($.tester);
    await phone.readBank();
    await _show(_purchase, id: 1);
    await phone.waitForTransactions([-3000]);
    expect(await ask('isCapturing'), 'true');
    await ask('leave $_bank not_taken');
    expect(await ask('inbox'), '1 $_bank');

    await phone.signOut();
    await _until(() async => await ask('inbox') == '0');
    await _until(() async => await ask('isCapturing') == 'false');
    await _show('Purchase 40.00 EUR at Cafe', id: 2);

    await phone.signIn();
    await phone.waitForWatched([_bank]);
    await _show('Purchase 50.00 EUR at Bakery', id: 3);
    await phone.waitForTransactions([-3000, -5000]);
  });

  patrolTest('two equal purchases at once are two, the same notification again '
      'is not a third', ($) async {
    final phone = await _Phone.start($.tester);
    await phone.readBank();
    final when = DateTime.now();

    await _show(_purchase, id: 1, when: when);
    await phone.waitForCanSpend('970.00');
    await _show(_purchase, id: 2, when: when);
    await phone.waitForCanSpend('940.00');
    await _show(_purchase, id: 2, when: when);
    await _show('Purchase 40.00 EUR at Cafe', id: 3);

    await phone.waitForCanSpend('900.00');
    await phone.waitForTransactions([-3000, -3000, -4000]);
    expect(await phone.serverRows('review_items'), isEmpty);
  });

  // The rest of it is in `LauncherIconTest`.
  patrolTest('S-34c a purchase is recorded after the change of the icon has '
      'closed the app', ($) async {
    final phone = await _Phone.start($.tester);
    await phone.readBank();
    await const AndroidAppIcon().show(AppPalette.forest);
    // Neither has been handled when the app is left.
    await ask('leave $_bank not_taken');
    await phone.recordUnsent(-1000);
    expect(await ask('isCapturing'), 'false');

    await ask('leaveUntilIcon ic_launcher_forest');
    expect(await ask('inbox'), '1 $_bank');
    expect(await phone.countUnsent(), 1);
    expect(await phone.amounts(), isEmpty);

    await _show(_purchase);
    await phone.waitForTransactions([-1000, -3000]);
    await phone.waitForItems(1);
    await _until(() async => await ask('inbox') == '0 $_bank');

    await ask('tapIcon IconForest');
    await phone.waitForCanSpend('960.00');
    expect(
      await phone.originals(),
      unorderedEquals([contains('not_taken'), contains(_purchase)]),
    );
  });

  // The last one: just after its start the emulator is busy with itself.
  patrolTest('S-1 a purchase of 30 is off "can spend" within 5 s', ($) async {
    final phone = await _Phone.start($.tester);
    await phone.readBank();
    await phone.waitForCanSpend('1,000.00');
    expect(await ask('isCapturing'), 'false');

    // The first one starts the capture.
    for (final (id, text, left) in [
      (1, _purchase, '970.00'),
      (2, 'Purchase 40.00 EUR at Cafe', '930.00'),
    ]) {
      final shownAt = await _show(text, id: id);
      await phone.waitForCanSpend(left);
      final took = DateTime.now().difference(shownAt);
      debugPrint('S-1 took $id: $took');
      expect(took, lessThanOrEqualTo(const Duration(seconds: 5)));
    }

    await phone.waitForTransactions([-3000, -4000]);
    final transactions = await phone.serverRows('transactions');
    expect(transactions.map((row) => row['kind']), everyElement('everyday'));
    expect(await phone.serverRows('review_items'), isEmpty);
    expect(find.textContaining('to review'), findsNothing);
  });
}

/// The app of a user who has 1,000 on the card and has given the access.
class _Phone {
  _Phone._(this._tester, this._login, this._other);

  static Future<_Phone> start(WidgetTester tester) async {
    final client = http.Client();
    addTearDown(client.close);
    addTearDown(() async {
      await ask('clear');
      await ask('access false');
    });
    final login = 'alex-${SecureRandomSource().uuid()}';
    final phone = _Phone._(tester, login, await seed(client, login));
    // Not asked in front of the app.
    await ask('letPost');
    await ask('access true');
    await openApp(tester, login);
    await waitFor(tester, find.byType(CanSpendBlock));

    return phone;
  }

  final WidgetTester _tester;
  final String _login;

  /// Another device of the user.
  final ApiClient _other;

  Session get _session =>
      (AppScope.of(_tester.element(find.byType(Navigator).first)).auth.state
              as SignedIn)
          .session;

  Future<String> get _card async =>
      (await _session.data.accounts.first).single.id;

  /// With a template of [_purchase].
  Future<void> readBank() async {
    await _session.data.importTemplate(
      SaveTemplate(
        _session.data.newCommandId(),
        template: TemplateDraft.fromText('$_title\n$_purchase', package: _bank),
      ),
      appLabel: _bankName,
      accountId: await _card,
      device: _session.deviceId,
    );
    await _until(() async => (await ask('inbox')).contains(_bank));
  }

  /// Without a template: everything from it waits.
  Future<void> readShell() async {
    await _session.data.submit(
      SaveNotificationSource(
        _session.data.newCommandId(),
        package: _shell,
        appLabel: 'Shell',
        templateId: null,
        accountId: await _card,
        silenceDays: defaultSilenceDays,
        warningHidden: false,
      ),
    );
    await waitForWatched([_shell]);
  }

  /// The sync has stopped, as it does when the app is left.
  Future<void> recordUnsent(int amount) async {
    final Session(:engine, :db, :data) = _session;
    await engine.stop();
    await db.enqueue(
      RecordTransaction(
        data.newCommandId(),
        accountId: await _card,
        amount: Money(amount, currencies['EUR']!),
        occurredAt: DateTime.now().toUtc(),
        intent: EntryIntent.everyday,
      ),
    );
  }

  Future<int> countUnsent() => _session.db.countUnsent();

  Future<void> waitForWatched(List<String> packages) =>
      _until(() async => await ask('inbox') == '0 ${packages.join(',')}');

  /// Until it is on the screen, without the end of the animations.
  Future<void> waitForCanSpend(String amount) async {
    final shown = find.descendant(
      of: find.byType(CanSpendBlock),
      matching: find.text(amount),
    );
    final waited = Stopwatch()..start();

    while (shown.evaluate().isEmpty) {
      if (waited.elapsed > const Duration(minutes: 1)) {
        fail('No $amount, found:\n${await _state()}');
      }
      await _tester.pump(const Duration(milliseconds: 50));
    }
  }

  /// Where a notification can be on its way from the inbox to the feed.
  Future<String> _state() async {
    final Session(:data, :db) = _session;
    final waiting = [
      'now: ${DateTime.now()}',
      'inbox: ${await ask('inbox')}, is capturing: ${await ask('isCapturing')}',
      for (final original in await data.originals())
        'original: ${original.postedAt}, recognized: ${original.isRecognized}',
      'unsent: ${await db.countUnsent()}',
      for (final entity in ['transactions', 'review_items'])
        for (final row in await serverRows(entity)) '$entity: $row',
    ];
    final feed = (await data.feed.first).view;

    return [
      ...waiting,
      for (final balance in feed?.current.balances ?? <BalanceView>[])
        'balance: ${balance.available}, as of ${balance.asOf}',
      'can spend: ${feed?.canSpend.untilPayout}',
    ].join('\n');
  }

  Future<List<Map<String, Object?>>> serverRows(String entity) async => [
    for (final change in (await _sync()).changes)
      if (change.entity == entity) ?change.row,
  ];

  Future<String> everythingOnServer() async =>
      jsonEncode([for (final change in (await _sync()).changes) change.row]);

  Future<SyncBatch> _sync() => _other.sync(0, todayOfUser(), Duration.zero);

  /// In minor units, in the order of their time.
  Future<List<int>> amounts() async {
    final rows = await serverRows('transactions');
    rows.sort((a, b) => '${a['occurred_at']}'.compareTo('${b['occurred_at']}'));

    return [for (final row in rows) row['amount']! as int];
  }

  Future<void> waitForTransactions(List<int> expected) =>
      _until(() async => '${await amounts()}' == '$expected', amounts);

  Future<void> waitForItems(int count) =>
      _until(() async => (await serverRows('review_items')).length == count);

  /// The saved texts.
  Future<List<String>> originals() async => [
    for (final original in await _session.data.originals()) original.text,
  ];

  Future<void> tap(String text) async {
    await waitFor(_tester, find.text(text));
    await _tester.ensureVisible(find.text(text).last);
    await _tester.pumpAndSettle();
    await _tester.tap(find.text(text).last);
    await _tester.pump();
  }

  Future<void> openBank() async {
    await tap('More');
    await tap('Bank notifications');
    await tap(_bankName);
  }

  Future<void> signOut() async {
    await tap('More');
    await tap('Data and account');
    await tap('Sign out');
    await waitFor(_tester, find.text('Server address'));
  }

  Future<void> signIn() async {
    await _tester.enterText(field('Server address'), serverAddress);
    await _tester.enterText(field('Login'), _login);
    await _tester.enterText(field('Password'), seededPassword);
    await _tester.pump();
    await _tester.tap(find.byType(FilledButton));
    await _tester.pump();
    await waitFor(_tester, find.byType(CanSpendBlock));
  }
}

/// [_bank] shows it, with [when] for its time. Gives the moment of it.
Future<DateTime> _show(
  String text, {
  int id = 1,
  DateTime? when,
  String? group,
  bool isSummary = false,
  bool isHidden = false,
}) async {
  final notification = jsonEncode({
    'id': id,
    'title': _title,
    'text': text,
    'when': ?when?.millisecondsSinceEpoch,
    'group': ?group,
    'isSummary': isSummary,
    'isHidden': isHidden,
  });
  final time = await ask('show ${base64Encode(utf8.encode(notification))}');

  return DateTime.fromMillisecondsSinceEpoch(int.parse(time));
}

/// Fails after a minute with [found].
Future<void> _until(
  Future<bool> Function() isTrue, [
  Future<Object?> Function()? found,
]) async {
  final waited = Stopwatch()..start();

  while (!await isTrue()) {
    if (waited.elapsed > const Duration(minutes: 1)) {
      fail('Waited too long, found: ${await found?.call()}');
    }

    await Future<void>.delayed(const Duration(milliseconds: 50));
  }
}
