import 'package:test/test.dart';

import '../support/auth_harness.dart';

const _password = 'correct horse';
const _text = "'); DROP TABLE accounts; -- \" \\ \$1 @name %s 😀";

void main() {
  test('test_sql_metacharacters_stored_verbatim', () async {
    final server = await AuthHarness.start();
    await server.createUser('anna', _password);
    final token = await server.token('anna', _password);
    await server.command(token, 'updateSettings', {'primaryCurrency': 'EUR'});

    final reply = await server.command(token, 'createAccount', {
      'name': _text,
      'type': 'everyday',
      'currencyRole': 'primary',
      'balance': {'minor': 1, 'currency': 'EUR'},
    });
    expect(reply.status, 200);

    await server.command(token, 'updateSettings', {'timeZone': 'Etc/UTC'});
    const template = '0c5d2b7e-3a4f-4b6c-8d1e-2f3a4b5c6d7e';
    await server.rows('''
      INSERT INTO templates (user_id, id, kind, body, version)
      SELECT id, '$template', 'statement', '{}', 1 FROM users
    ''');
    for (final (type, payload) in [
      (
        'saveNotificationSource',
        {
          'package': _text,
          'appLabel': _text,
          'accountId':
              (reply.json!['result']! as Map<String, Object?>)['accountId'],
          'silenceDays': 3,
          'warningHidden': false,
        },
      ),
      (
        'recordNotification',
        {
          'sourceRef': '7e0c5d2b-3a4f-4b6c-8d1e-2f3a4b5c6d7e',
          'notificationKey': 'a1' * 32,
          'package': _text,
          'postedAt': '2026-12-24T00:00:00Z',
          'parsed': {
            'amount': {'minor': -1, 'currency': 'EUR'},
            'isHold': false,
            'merchant': _text,
            'balanceKind': 'available',
          },
        },
      ),
      (
        'importStatement',
        {
          'accountId':
              (reply.json!['result']! as Map<String, Object?>)['accountId'],
          'fileName': _text,
          'fileHash': 'a1' * 32,
          'period': {'from': '2026-12-24', 'to': '2026-12-24'},
          'lines': [
            for (final i in [1, 2])
              {
                'lineNo': i,
                'amount': {'minor': -100 * i, 'currency': 'EUR'},
                'occurredOn': '2026-12-24',
                'statementLine': '$_text$i',
                'externalId': '$_text$i',
                'merchant': _text,
              },
          ],
          'templateId': template,
          'signatureInvalidAccepted': false,
        },
      ),
    ]) {
      final reply = await server.command(token, type, payload);
      expect(reply.status, 200, reason: '$type ${reply.json}');
    }

    final changes = (await server.sync(token)).json!['changes']! as List;
    final account = changes.cast<Map<String, Object?>>().singleWhere(
      (change) => change['entity'] == 'accounts',
    );
    expect(account['row'], containsPair('name', _text));
    expect(await server.rows('SELECT name FROM accounts'), [
      [_text],
    ]);
    expect(
      await server.rows(
        'SELECT merchant, statement_line, external_id FROM transactions '
        'ORDER BY amount DESC',
      ),
      [
        [_text, null, null],
        [_text, '${_text}1', '${_text}1'],
        [_text, '${_text}2', '${_text}2'],
      ],
    );
    expect(await server.rows('SELECT file_name FROM imports'), [
      [_text],
    ]);
    expect(
      await server.rows('SELECT package, app_label FROM notification_sources'),
      [
        [_text, _text],
      ],
    );
  });
}
