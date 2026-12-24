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

    final changes = (await server.sync(token)).json!['changes']! as List;
    final account = changes.cast<Map<String, Object?>>().singleWhere(
      (change) => change['entity'] == 'accounts',
    );
    expect(account['row'], containsPair('name', _text));
    expect(await server.rows('SELECT name FROM accounts'), [
      [_text],
    ]);
  });
}
