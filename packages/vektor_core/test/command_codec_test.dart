import 'dart:convert';

import 'package:test/test.dart';
import 'package:vektor_core/vektor_core.dart';

const _id = '3f2504e0-4f89-41d3-9a0c-0305e82c3301';

Map<String, Object?> _command(String type, Map<String, Object?> payload) => {
  'id': _id,
  'type': type,
  'payload': payload,
};

Map<String, Object?> _money(Object? minor, [String currency = 'EUR']) => {
  'minor': minor,
  'currency': currency,
};

Map<String, Object?> _account([Map<String, Object?> changes = const {}]) =>
    _command('createAccount', {
      'name': 'Everyday card',
      'type': 'everyday',
      'currencyRole': 'primary',
      'balance': _money(-1050),
      ...changes,
    });

Map<String, Object?> _settings(Map<String, Object?> payload) =>
    _command('updateSettings', payload);

void main() {
  test('CommandCodec decodes what it encodes', () {
    for (final json in [
      _account(),
      _account({'type': 'savings', 'currencyRole': 'second'}),
      _command('deleteAccount', {'accountId': _id}),
      _command('terminateSession', {'sessionId': _id}),
      _settings({}),
      _settings({
        'language': 'ru',
        'timeZone': 'Europe/Berlin',
        'primaryCurrency': 'EUR',
        'secondCurrency': 'USD',
        'thresholds': {'primary': _money(20000), 'second': _money(1, 'USD')},
        'modules': ['debts', 'secondCurrency', 'sharedExpenses', 'scenarios'],
        'setupStep': 'threshold',
      }),
    ]) {
      final command = CommandCodec.decode(json);

      expect(command.offlineCapable, isFalse);
      expect(jsonDecode(jsonEncode(CommandCodec.encode(command))), json);
    }
  });

  test('CommandCodec gives typed commands', () {
    final command = CommandCodec.decode(_account());

    expect(
      command,
      isA<CreateAccount>()
          .having((c) => c.id, 'id', CommandId.parse(_id))
          .having((c) => c.type, 'type', AccountType.everyday)
          .having((c) => c.currencyRole, 'currencyRole', CurrencyRole.primary)
          .having(
            (c) => c.balance,
            'balance',
            Money(-1050, currencies['EUR']!),
          ),
    );
  });

  test('CommandCodec gives the currencies of the settings', () {
    final command = CommandCodec.decode(
      _settings({'primaryCurrency': 'EUR', 'secondCurrency': 'JPY'}),
    );

    expect(
      command,
      isA<UpdateSettings>()
          .having((c) => c.primaryCurrency, 'primary', currencies['EUR'])
          .having((c) => c.secondCurrency, 'second', currencies['JPY']),
    );
  });

  test('test_codec_rejects_unknown_fields_and_limits', () {
    const limit = 1000000000000000;

    for (final json in [
      _account({'name': 'a' * 200}),
      _account({'balance': _money(limit)}),
      _account({'balance': _money(-limit)}),
    ]) {
      expect(CommandCodec.decode(json), isA<CreateAccount>());
    }

    for (final (json, field) in <(Object?, String)>[
      (null, ''),
      ([_account()], ''),
      ({..._account(), 'userId': _id}, 'userId'),
      ({..._account(), 'id': 'x'}, 'id'),
      ({..._account(), 'type': 'CreateAccount'}, 'type'),
      ({..._account(), 'type': 'dropEverything'}, 'type'),
      ({'id': _id, 'type': 'createAccount'}, 'payload'),
      (_account({'status': 'archived'}), 'payload.status'),
      (_account({'name': null}), 'payload.name'),
      (_account({'name': 1}), 'payload.name'),
      (_account({'name': ' '}), 'payload.name'),
      (_account({'name': 'a' * 201}), 'payload.name'),
      (_account({'name': 'a\u0000b'}), 'payload.name'),
      (_account({'type': 'crypto'}), 'payload.type'),
      (_account({'currencyRole': 'third'}), 'payload.currencyRole'),
      (_account({'balance': 100}), 'payload.balance'),
      (_account({'balance': _money(limit + 1)}), 'payload.balance.minor'),
      (_account({'balance': _money(-limit - 1)}), 'payload.balance.minor'),
      (_account({'balance': _money(-1 << 63)}), 'payload.balance.minor'),
      (_account({'balance': _money(1.5)}), 'payload.balance.minor'),
      (_account({'balance': _money('1')}), 'payload.balance.minor'),
      (_account({'balance': _money(1, 'eur')}), 'payload.balance.currency'),
      (
        _account({
          'balance': {..._money(1), 'x': 1},
        }),
        'payload.balance.x',
      ),
      (_command('deleteAccount', {}), 'payload.accountId'),
      (_command('deleteAccount', {'accountId': 'x'}), 'payload.accountId'),
      (_command('terminateSession', {}), 'payload.sessionId'),
      (_command('terminateSession', {'sessionId': 'x'}), 'payload.sessionId'),
      (_settings({'login': 'other'}), 'payload.login'),
      (_settings({'language': 'de'}), 'payload.language'),
      (_settings({'primaryCurrency': 'eur'}), 'payload.primaryCurrency'),
      (_settings({'secondCurrency': 978}), 'payload.secondCurrency'),
      (_settings({'timeZone': ''}), 'payload.timeZone'),
      (_settings({'timeZone': 'a' * 201}), 'payload.timeZone'),
      (
        _settings({
          'thresholds': {'primary': _money(-1)},
        }),
        'payload.thresholds.primary',
      ),
      (
        _settings({
          'modules': ['debts', 'admin'],
        }),
        'payload.modules[1]',
      ),
      (
        _settings({
          'modules': ['debts', 'debts'],
        }),
        'payload.modules',
      ),
      (_settings({'setupStep': 'unknown'}), 'payload.setupStep'),
    ]) {
      expect(
        () => CommandCodec.decode(json),
        throwsA(
          isA<DomainError>()
              .having((e) => e.code, 'code', DomainErrorCode.invalidPayload)
              .having((e) => e.params, 'params', {'field': field}),
        ),
        reason: field,
      );
    }
  });
}
