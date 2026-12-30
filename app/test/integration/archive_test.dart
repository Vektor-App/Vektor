@Tags(['harness'])
library;

import 'package:test/test.dart';
import 'package:vektor_app/src/local/template_row.dart';
import 'package:vektor_core/vektor_core.dart';

import '../support/capture_harness.dart';

const _minute = Duration(minutes: 1);

void main() {
  late CaptureHarness phone;
  setUp(() async => phone = await CaptureHarness.start());

  test('S-26c: a notification of an archived account waits, a phone without a '
      'connection too, until the app has another account', () async {
    await phone.choose();
    final data = phone.session.data;
    final card = await phone.card;
    final result = await phone.other.command(
      CreateAccount(
        data.newCommandId(),
        name: 'Second card',
        type: AccountType.everyday,
        currencyRole: CurrencyRole.primary,
        balance: Money(50000, eur),
      ),
    );
    final second = (result.result! as Map)['accountId']! as String;
    phone.post(purchase, ago: _minute * 9);
    phone.startCapture();
    await phone.settled();
    // It waits in the review.
    await data.submit(
      RecordTransaction(
        data.newCommandId(),
        accountId: card,
        amount: Money(-30000, eur),
        occurredAt: phone.now.subtract(_minute * 8),
        intent: EntryIntent.review,
      ),
    );
    expect(await phone.amounts(), [-2360, -30000]);

    // The phone still takes the account for the one of the app.
    phone.client.isOnline = false;
    phone.post(purchase);
    await until(() async => phone.channel.isEmpty);
    await phone.stopCapture();
    await phone.other.command(
      ArchiveAccount(
        data.newCommandId(),
        accountId: card,
        balanceConfirmed: true,
      ),
    );
    final bound = await data.notificationSources.first;
    expect(bound.single.accountId, card);
    expect(await phone.db.countUnsent(), 1);

    phone.client.isOnline = true;
    phone.startCapture();
    await phone.settled();

    expect(phone.client.notifications.last['parsed'], isNotNull);
    expect(await phone.amounts(), [-2360, -30000]);
    expect(
      [
        for (final row in await phone.serverRows('review_items'))
          (row['kind'], row['status'], row['reason']),
      ],
      unorderedEquals([
        ('large', 'waiting', null),
        ('unrecognized', 'waiting', 'unbound'),
      ]),
    );
    await until(
      () async =>
          (await data.notificationSources.first).single.accountId == null,
    );
    // Nothing of the card is in it.
    expect((await data.feed.first).view!.canSpend.untilPayout.minor, 50000);

    final NotificationSource(:appLabel, :templateId, :silenceDays) =
        (await data.notificationSources.first).single;
    await data.submit(
      SaveNotificationSource(
        data.newCommandId(),
        package: bank,
        appLabel: appLabel,
        templateId: templateId,
        accountId: second,
        silenceDays: silenceDays,
        warningHidden: false,
      ),
    );
    await phone.ingest.rerun(CaptureHarness.templateOf(purchase));
    await phone.settled();

    final rows = await phone.serverRows('transactions');
    expect(
      [
        for (final row in rows)
          if (row['account_id'] == second) row['amount'],
      ],
      [-2360],
    );
    expect(rows, hasLength(3));
    expect(await phone.itemStatuses(), isNot(contains('waiting')));
  });
}
