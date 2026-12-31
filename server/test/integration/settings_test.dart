import 'package:test/test.dart';

import '../support/auth_harness.dart';

const _password = 'correct horse';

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

  Future<Reply> send(Map<String, Object?> payload) =>
      server.command(token, 'updateSettings', payload);

  Future<void> save(Map<String, Object?> payload) async =>
      expect((await send(payload)).status, 200, reason: '$payload');

  Future<void> createAccount(String role, String currency) async {
    final reply = await server.command(token, 'createAccount', {
      'name': 'Card',
      'type': 'everyday',
      'currencyRole': role,
      'balance': _money(1, currency),
    });
    expect(reply.status, 200);
  }

  /// Expects that [payload] is refused because of [field] and changes nothing,
  /// not even the language sent with it.
  Future<void> refuses(Map<String, Object?> payload, String field) async {
    final before = await server.dump();
    expect(
      await send({'language': 'ru', ...payload}),
      isError(422, 'invalidPayload', {'field': 'payload.$field'}),
      reason: '$payload',
    );
    expect(await server.dump(), before, reason: '$payload');
  }

  /// Currencies and thresholds as they are stored.
  Future<List<Object?>> stored() async => (await server.rows(
    'SELECT primary_currency, second_currency, threshold_primary, '
    'threshold_second FROM users',
  )).single;

  test('S-3d: language changed on one device', () async {
    await save({'language': 'en'});
    final other = await server.token('anna', _password, deviceId: deviceB);
    final since = (await server.sync(other)).json!['rev']! as int;

    await save({'language': 'ru'});

    final batch = (await server.sync(other, since: since)).json!;
    final change =
        (batch['changes']! as List<Object?>).single! as Map<String, Object?>;
    expect(change['entity'], 'users');
    expect(change['row'], containsPair('language', 'ru'));
  });

  test('S-3d: Ukrainian is stored and sent', () async {
    await save({'language': 'uk'});

    final batch = (await server.sync(token)).json!;
    final user = (batch['changes']! as List<Object?>)
        .cast<Map<String, Object?>>()
        .singleWhere((change) => change['entity'] == 'users');
    expect(user['row'], containsPair('language', 'uk'));
  });

  test('the primary currency is fixed once there is an account', () async {
    await save({'primaryCurrency': 'EUR'});
    await save({'primaryCurrency': 'JPY'});
    await createAccount('primary', 'JPY');

    await refuses({'primaryCurrency': 'EUR'}, 'primaryCurrency');
    // The same value is not a change.
    await save({'primaryCurrency': 'JPY'});

    // The commands of phase 60 archive an account.
    await server.rows("UPDATE accounts SET status = 'archived'");
    await refuses({'primaryCurrency': 'EUR'}, 'primaryCurrency');
    expect(await stored(), ['JPY', null, null, null]);
  });

  test('the second currency is fixed once there is an account in it', () async {
    await save({
      'primaryCurrency': 'EUR',
      'modules': ['secondCurrency'],
    });
    await createAccount('primary', 'EUR');

    // An account in the primary one does not fix it.
    await save({'secondCurrency': 'USD'});
    await save({'secondCurrency': 'JPY'});
    await createAccount('second', 'JPY');

    await refuses({'secondCurrency': 'USD'}, 'secondCurrency');
    await server.rows("UPDATE accounts SET status = 'archived'");
    await refuses({'secondCurrency': 'USD'}, 'secondCurrency');

    // The same value is not a change, also without the module.
    await save({'secondCurrency': 'JPY', 'modules': <String>[]});
    expect(await stored(), ['EUR', 'JPY', null, null]);
  });

  test('an account in the second currency fixes the primary one too', () async {
    await save({
      'primaryCurrency': 'EUR',
      'secondCurrency': 'USD',
      'modules': ['secondCurrency'],
    });
    await createAccount('second', 'USD');

    await refuses({'primaryCurrency': 'JPY'}, 'primaryCurrency');
  });

  test('the primary currency can be set after a second account', () async {
    await save({
      'secondCurrency': 'USD',
      'modules': ['secondCurrency'],
    });
    await createAccount('second', 'USD');

    await refuses({'primaryCurrency': 'USD'}, 'primaryCurrency');
    await save({'primaryCurrency': 'EUR'});
    await refuses({'primaryCurrency': 'JPY'}, 'primaryCurrency');
    expect(await stored(), ['EUR', 'USD', null, null]);
  });

  test('an account of another user fixes nothing', () async {
    const settings = {
      'primaryCurrency': 'EUR',
      'secondCurrency': 'USD',
      'modules': ['secondCurrency'],
    };
    await save(settings);
    await createAccount('second', 'USD');
    await server.createUser('boris', _password);
    token = await server.token('boris', _password);

    await save(settings);
    await save({'primaryCurrency': 'JPY', 'secondCurrency': 'CHF'});
  });

  test('the two currencies differ', () async {
    const modules = {
      'modules': ['secondCurrency'],
    };
    await refuses({
      ...modules,
      'primaryCurrency': 'EUR',
      'secondCurrency': 'EUR',
    }, 'secondCurrency');

    await save({...modules, 'primaryCurrency': 'EUR', 'secondCurrency': 'USD'});
    await refuses({'secondCurrency': 'EUR'}, 'secondCurrency');
    await refuses({'primaryCurrency': 'USD'}, 'primaryCurrency');

    // The second one still exists when its module is off.
    await save({'modules': <String>[]});
    await refuses({'primaryCurrency': 'USD'}, 'primaryCurrency');

    await save({...modules, 'primaryCurrency': 'USD', 'secondCurrency': 'EUR'});
    expect(await stored(), ['USD', 'EUR', null, null]);
  });

  test('the thresholds are in the currencies of the user', () async {
    final eur = _money(20000, 'EUR');
    final usd = _money(100, 'USD');
    await refuses({
      'thresholds': {'primary': eur},
    }, 'thresholds.primary');

    await save({
      'primaryCurrency': 'EUR',
      'thresholds': {'primary': eur},
    });
    await refuses({
      'thresholds': {'primary': usd},
    }, 'thresholds.primary');
    await refuses({
      'thresholds': {'primary': eur, 'second': usd},
    }, 'thresholds.second');

    await save({
      'modules': ['secondCurrency'],
      'secondCurrency': 'USD',
      'thresholds': {'primary': eur, 'second': usd},
    });
    await refuses({
      'thresholds': {'primary': eur, 'second': eur},
    }, 'thresholds.second');

    // Without the second one it does not change.
    await save({
      'thresholds': {'primary': _money(0, 'EUR')},
    });
    expect(await stored(), ['EUR', 'USD', 0, 100]);
  });

  test('a changed currency needs a new threshold', () async {
    Map<String, Object?> thresholds(String primary, [String? second]) => {
      'thresholds': {
        'primary': _money(7, primary),
        if (second != null) 'second': _money(8, second),
      },
    };
    await save({
      'primaryCurrency': 'EUR',
      'secondCurrency': 'USD',
      'modules': ['secondCurrency'],
    });

    // The threshold is not set yet.
    await save({'primaryCurrency': 'JPY', 'secondCurrency': 'CHF'});
    await save(thresholds('JPY', 'CHF'));

    await refuses({'primaryCurrency': 'EUR'}, 'thresholds');
    await refuses({
      'primaryCurrency': 'EUR',
      ...thresholds('JPY'),
    }, 'thresholds.primary');
    await refuses({'secondCurrency': 'USD'}, 'thresholds');
    await refuses({
      'secondCurrency': 'USD',
      ...thresholds('JPY'),
    }, 'thresholds');

    // The same currency needs none.
    await save({'primaryCurrency': 'JPY', 'secondCurrency': 'CHF'});
    await save({'primaryCurrency': 'EUR', ...thresholds('EUR')});
    await save({'secondCurrency': 'USD', ...thresholds('EUR', 'USD')});
    expect(await stored(), ['EUR', 'USD', 7, 8]);
  });

  test('one module is turned without the others', () async {
    Future<Object?> modules() async =>
        (await server.rows('SELECT modules FROM users')).single.single;
    Map<String, Object?> turn(String name, {required bool isOn}) => {
      'module': {'name': name, 'isOn': isOn},
    };
    await save({
      'modules': ['debts'],
    });

    await save(turn('secondCurrency', isOn: true));
    // Twice is the same as once.
    await save(turn('secondCurrency', isOn: true));
    expect(await modules(), unorderedEquals(['debts', 'secondCurrency']));

    // Together with the currency, which needs the module.
    await save(turn('secondCurrency', isOn: false));
    await save({
      ...turn('secondCurrency', isOn: true),
      'primaryCurrency': 'EUR',
      'secondCurrency': 'USD',
    });
    await save(turn('debts', isOn: false));
    await save(turn('debts', isOn: false));
    expect(await modules(), ['secondCurrency']);

    await refuses({
      ...turn('debts', isOn: true),
      'modules': <String>[],
    }, 'module');
  });

  test('two devices turn different modules at once, both stay', () async {
    await save({
      'modules': ['debts'],
    });

    for (final isOn in [true, false]) {
      await Future.wait([
        save({
          'module': {'name': 'secondCurrency', 'isOn': isOn},
        }),
        save({
          'module': {'name': 'debts', 'isOn': !isOn},
        }),
      ]);
      expect((await server.rows('SELECT modules FROM users')).single.single, [
        isOn ? 'secondCurrency' : 'debts',
      ]);
    }
  });

  test('the step of the setup never goes back', () async {
    Future<Object?> step() async =>
        (await server.rows('SELECT setup_step, language FROM users')).single;

    await save({
      'primaryCurrency': 'EUR',
      'timeZone': 'Europe/Berlin',
      'setupStep': 'threshold',
    });
    // A device that was behind: the rest of the command counts.
    await save({'language': 'ru', 'setupStep': 'accounts'});
    expect(await step(), ['threshold', 'ru']);
    await save({'language': 'en', 'setupStep': 'threshold'});
    expect(await step(), ['threshold', 'en']);

    await save({'setupStep': 'done'});
    for (final earlier in ['language', 'modules', 'income', 'notifications']) {
      await save({'language': 'ru', 'setupStep': earlier});
      expect(await step(), ['done', 'ru'], reason: earlier);
    }
    await save({'setupStep': 'done'});
    expect(await server.rows('SELECT 1 FROM periods'), hasLength(1));
  });
}
