import 'package:test/test.dart';

import '../support/auth_harness.dart';

const _password = 'correct horse';
const _text = 'Paid 45.00 at Corner shop';

void main() {
  late AuthHarness server;
  late String token;

  setUp(() async {
    server = await AuthHarness.start();
    await server.createUser('anna', _password);
    token = await server.token('anna', _password);
    await server.sync(token);
  });

  /// Refused because of [field], and [_text] is nowhere.
  Future<void> refuses(
    String type,
    Map<String, Object?> payload,
    String field,
  ) async {
    final before = await server.dump();
    final reply = await server.command(token, type, payload);

    expect(
      reply,
      isError(422, 'invalidPayload', {'field': 'payload.$field'}),
      reason: field,
    );
    expect('${reply.json}', isNot(contains(_text)));
    expect(server.log.toString(), isNot(contains(_text)));
    expect(await server.dump(), before);
  }

  test('test_server_rejects_template_body_with_unknown_keys', () async {
    for (final key in ['sample', 'samples', 'text', 'accountId']) {
      await refuses('saveTemplate', {
        'template': {
          'kind': 'notification',
          'package': 'com.example.bank',
          'amount': r'(?<amount>\d+)',
          'balanceKind': 'available',
          key: _text,
        },
      }, 'template.$key');
    }
  });

  test('the text of a notification is not taken', () async {
    final notification = {
      'sourceRef': '7e0c5d2b-3a4f-4b6c-8d1e-2f3a4b5c6d7e',
      'notificationKey': 'a1' * 32,
      'package': 'com.example.bank',
      'postedAt': '2026-12-24T00:00:00Z',
    };

    await refuses('recordNotification', {
      ...notification,
      'text': _text,
    }, 'text');
    await refuses('recordNotification', {
      ...notification,
      'notificationKey': _text,
    }, 'notificationKey');
    await refuses('recordNotification', {
      ...notification,
      'parsed': {
        'amount': {'minor': -4500, 'currency': 'EUR'},
        'isHold': false,
        'balanceKind': 'available',
        'text': _text,
      },
    }, 'parsed.text');
  });
}
