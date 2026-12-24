import 'dart:convert';

import 'package:test/test.dart';
import 'package:vektor_core/vektor_core.dart';

const _id = '3f2504e0-4f89-41d3-9a0c-0305e82c3301';

void main() {
  test('SyncBatch keeps its JSON form', () {
    final json = {
      'rev': 7,
      'changes': [
        {
          'entity': 'users',
          'id': _id,
          'op': 'upsert',
          'row': {
            'login': 'anna',
            'second_currency': null,
            'modules': ['debts'],
          },
        },
        {'entity': 'sessions', 'id': _id, 'op': 'delete'},
      ],
      'hasMore': true,
    };

    final batch = SyncBatch.fromJson(jsonDecode(jsonEncode(json)));

    expect(jsonDecode(jsonEncode(batch.toJson())), json);
  });

  test('a batch of a newer server can be read', () {
    final batch = SyncBatch.fromJson({
      'rev': 7,
      'changes': [
        {'entity': 'rockets', 'id': _id, 'op': 'delete', 'by': 'boris'},
      ],
      'hasMore': false,
      'news': 1,
    });

    expect(batch.changes.single.entity, 'rockets');
  });
}
