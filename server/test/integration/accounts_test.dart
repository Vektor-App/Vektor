import 'package:test/test.dart';

import '../support/auth_harness.dart';

const _password = 'correct horse';
const _unknownId = '1c6b1f0a-7d2e-4c3b-9a8f-0e1d2c3b4a59';

Map<String, Object?> _money(int minor, String currency) => {
  'minor': minor,
  'currency': currency,
};

void main() {
  late AuthHarness server;
  late String token;

  setUp(() async {
    server = await AuthHarness.start();
    await server.createUser('anna', _password);
    token = await server.token('anna', _password);
  });

  Future<Reply> settings(Map<String, Object?> payload) =>
      server.command(token, 'updateSettings', payload);

  Future<Reply> create(
    String name,
    Map<String, Object?> balance, {
    String type = 'everyday',
    String role = 'primary',
  }) => server.command(token, 'createAccount', {
    'name': name,
    'type': type,
    'currencyRole': role,
    'balance': balance,
  });

  Future<Reply> delete(String id) =>
      server.command(token, 'deleteAccount', {'accountId': id});

  String idOf(Reply created) =>
      (created.json!['result']! as Map<String, Object?>)['accountId']!
          as String;

  /// What the replica of a new device gets of [entity], the oldest change first.
  Future<List<Map<String, Object?>>> replica(String entity) async => [
    for (final change
        in ((await server.sync(token)).json!['changes']! as List<Object?>)
            .cast<Map<String, Object?>>())
      if (change['entity'] == entity) change,
  ];

  test('S-3a: setup interrupted after the accounts', () async {
    for (final payload in [
      {
        'language': 'en',
        'primaryCurrency': 'EUR',
        'timeZone': 'Europe/Berlin',
        'setupStep': 'modules',
      },
      {'modules': <String>[], 'setupStep': 'accounts'},
    ]) {
      expect((await settings(payload)).status, 200);
    }
    final card = await create('Card', _money(-1050, 'EUR'));
    final savings = await create(
      'Deposit',
      _money(1000000000000000, 'EUR'),
      type: 'savings',
    );
    expect([card.status, savings.status], [200, 200]);
    expect((await settings({'setupStep': 'threshold'})).status, 200);

    await server.logout(token);
    server.clock.advance(const Duration(days: 1));
    token = await server.token('anna', _password, deviceId: deviceB);

    final user = (await replica('users')).single['row'];
    expect(user, containsPair('setup_step', 'threshold'));
    expect(user, containsPair('primary_currency', 'EUR'));
    expect(
      [for (final change in await replica('accounts')) change['row']],
      [
        for (final (id, name, type) in [
          (idOf(card), 'Card', 'everyday'),
          (idOf(savings), 'Deposit', 'savings'),
        ])
          {
            'id': id,
            'name': name,
            'type': type,
            'currency_role': 'primary',
            'status': 'active',
            'archived_at': null,
          },
      ],
    );
    expect(
      [for (final change in await replica('balance_snapshots')) change['row']],
      [
        for (final (id, amount) in [
          (idOf(card), -1050),
          (idOf(savings), 1000000000000000),
        ])
          {
            'id': isNot(id),
            'account_id': id,
            'amount': amount,
            'kind': 'available',
            'source': 'manual',
            'moment': '2026-12-24T00:00:00.000Z',
            'moment_rank': 1,
            'import_id': null,
            'date': null,
            'recorded_at': '2026-12-24T00:00:00.000Z',
            'transaction_id': null,
          },
      ],
    );
  });

  test('S-3c: second currency without the module', () async {
    await settings({'primaryCurrency': 'EUR'});
    final before = await server.dump();

    Future<Reply> createSecond() =>
        create('Dollars', _money(500, 'USD'), role: 'second');

    expect(
      await createSecond(),
      isError(422, 'secondCurrencyModuleOff', isEmpty),
    );
    expect(
      await settings({'secondCurrency': 'USD'}),
      isError(422, 'secondCurrencyModuleOff', isEmpty),
    );
    expect(await server.dump(), before);

    expect(
      (await settings({
        'modules': ['secondCurrency'],
        'secondCurrency': 'USD',
      })).status,
      200,
    );
    expect((await createSecond()).status, 200);
    expect(
      (await settings({
        'thresholds': {
          'primary': _money(20000, 'EUR'),
          'second': _money(15000, 'USD'),
        },
      })).status,
      200,
    );
    expect(
      (await replica('users')).single['row'],
      allOf(
        containsPair('threshold_primary', 20000),
        containsPair('threshold_second', 15000),
      ),
    );

    // The module goes off in the same command.
    final on = await server.dump();
    expect(
      await settings({'modules': <String>[], 'secondCurrency': 'CHF'}),
      isError(422, 'secondCurrencyModuleOff', isEmpty),
    );
    expect(await server.dump(), on);

    // Off again: the account stays, a new one is refused.
    expect((await settings({'modules': <String>[]})).status, 200);
    expect(await createSecond(), isError(422, 'secondCurrencyModuleOff'));
    expect(await replica('accounts'), hasLength(1));
  });

  test('the balance is in the currency of the account', () async {
    final wrong = isError(422, 'invalidPayload', {'field': 'payload.balance'});

    // The currencies are not set yet.
    expect(await create('Card', _money(1, 'EUR')), wrong);
    await settings({
      'modules': ['secondCurrency'],
    });
    expect(await create('Card', _money(1, 'USD'), role: 'second'), wrong);

    await settings({'primaryCurrency': 'EUR', 'secondCurrency': 'USD'});
    expect(await create('Card', _money(1, 'USD')), wrong);
    expect(await create('Card', _money(1, 'EUR'), role: 'second'), wrong);

    expect(await replica('accounts'), isEmpty);
    expect(await replica('balance_snapshots'), isEmpty);
  });

  test('a repeated CreateAccount makes one account', () async {
    await settings({'primaryCurrency': 'EUR'});
    Future<Reply> send() => server.command(token, 'createAccount', {
      'name': 'Card',
      'type': 'everyday',
      'currencyRole': 'primary',
      'balance': _money(1, 'EUR'),
    }, id: _unknownId);

    final first = await send();
    expect(first.status, 200);
    expect((await send()).json, first.json);
    expect(await replica('accounts'), hasLength(1));
  });

  test('an account without transactions is deleted', () async {
    await settings({'primaryCurrency': 'EUR'});
    final kept = idOf(await create('Card', _money(1, 'EUR')));
    final gone = idOf(await create('Typo', _money(2, 'EUR')));

    expect((await delete(gone)).status, 200);

    for (final entity in ['accounts', 'balance_snapshots']) {
      final changes = await replica(entity);
      expect(
        [for (final change in changes) change['op']],
        ['upsert', 'delete'],
        reason: entity,
      );
    }
    expect(await server.rows('SELECT id::text FROM accounts'), [
      [kept],
    ]);
    expect(
      await server.rows('SELECT account_id::text FROM balance_snapshots'),
      [
        [kept],
      ],
    );

    expect(await delete(gone), isError(422, 'notFound', isEmpty));
    expect(await delete(_unknownId), isError(422, 'notFound', isEmpty));
  });

  test('an account with a transaction is not deleted', () async {
    await settings({'primaryCurrency': 'EUR'});
    final other = idOf(await create('Cash', _money(1, 'EUR')));

    // One that was deleted or cancelled still has its history.
    for (final (status, deletedAt) in [
      ('posted', 'NULL'),
      ('posted', 'now()'),
      ('cancelled', 'NULL'),
    ]) {
      final id = idOf(await create('Card', _money(1, 'EUR')));
      await server.rows('''
        INSERT INTO transactions (user_id, id, account_id, amount, occurred_on,
          source, status, kind, deleted_at)
        SELECT user_id, gen_random_uuid(), id, -5, '2026-12-24', 'manual',
          '$status', 'everyday', $deletedAt
        FROM accounts WHERE id = '$id'
      ''');
      final before = await server.dump();

      expect(
        await delete(id),
        isError(422, 'accountHasTransactions', isEmpty),
        reason: '$status, deleted at $deletedAt',
      );
      expect(await server.dump(), before);
    }

    expect((await delete(other)).status, 200);
  });
}
