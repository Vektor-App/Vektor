import 'package:test/test.dart';
import 'package:vektor_core/vektor_core.dart';

const _id = '3f2504e0-4f89-41d3-9a0c-0305e82c3301';
const _otherId = '9b2d7c1a-6e5f-4a3b-8c9d-1e2f3a4b5c6d';

Map<String, Object?> _money(Object? minor) => {
  'minor': minor,
  'currency': 'EUR',
};

Map<String, Object?> _line([Map<String, Object?> changes = const {}]) => {
  'lineNo': 1,
  'amount': _money(-4500),
  'occurredOn': '2026-12-15',
  'statementLine': '15.12;Coffee Shop;-45,00',
  ...changes,
};

Map<String, Object?> _request([Map<String, Object?> changes = const {}]) => {
  'accountId': _id,
  'fileName': 'statement.csv',
  'fileHash': 'a1' * 32,
  'period': {'from': '2026-12-01', 'to': '2026-12-31'},
  'lines': [_line()],
  'templateId': _otherId,
  'signatureInvalidAccepted': false,
  ...changes,
};

ImportLine _read([
  String text = 'Coffee  Shop',
  Map<String, Object?> changes = const {},
]) => CommandCodec.decodeImport(
  _request({
    'lines': [
      _line({'statementLine': text, ...changes}),
    ],
  }),
).lines.single;

void main() {
  test('an import is read as it was written', () {
    for (final json in [
      _request(),
      _request({
        'lines': <Object>[],
        'balance': {'amount': _money(1), 'date': '2026-12-31'},
      }),
      _request({
        'lines': [
          _line({
            'lineNo': 7,
            'occurredAt': '2026-12-15T10:00:00.000Z',
            'merchant': 'Coffee Shop',
            'externalId': 'tx-1',
          }),
          // As the bank has written it.
          _line({'statementLine': "\t'); DROP TABLE x; -- \u0007 😀 "}),
          _line({'lineNo': 3, 'statementLine': 'a' * 1000}),
        ],
        'balance': {'amount': _money(-1), 'date': '2026-12-31'},
        'signatureInvalidAccepted': true,
      }),
    ]) {
      expect(CommandCodec.decodeImport(json).toJson(), json);

      final command = {'id': _id, 'type': 'importStatement', 'payload': json};
      expect(CommandCodec.encode(CommandCodec.decode(command)), command);
    }
  });

  test('a wrong field of an import is refused', () {
    for (final (changes, field) in [
      (<String, Object?>{'header': 'x'}, 'header'),
      ({'unparsed': <Object>[]}, 'unparsed'),
      ({'accountId': 'x'}, 'accountId'),
      ({'fileName': ' '}, 'fileName'),
      ({'fileName': 'a' * 201}, 'fileName'),
      ({'fileHash': 'A1' * 32}, 'fileHash'),
      ({'templateId': null}, 'templateId'),
      ({'signatureInvalidAccepted': null}, 'signatureInvalidAccepted'),
      (
        {
          'period': {'from': '2026-12-02', 'to': '2026-12-01'},
        },
        'period.to',
      ),
      (
        {
          'balance': {'amount': _money(1), 'date': '2026-12-32'},
        },
        'balance.date',
      ),
      (
        {
          'balance': {'amount': _money(1), 'date': '2026-12-31', 'x': 1},
        },
        'balance.x',
      ),
      (
        {
          'lines': [
            for (var i = 0; i < 10001; i++) _line({'lineNo': i}),
          ],
        },
        'lines',
      ),
      // Nothing to import.
      ({'lines': <Object>[]}, 'lines'),
      // One number is one line.
      (
        {
          'lines': [_line(), _line()],
        },
        'lines',
      ),
      for (final (line, field) in [
        ({'text': 'x'}, 'text'),
        ({'lineNo': null}, 'lineNo'),
        ({'amount': _money(1000000000000001)}, 'amount.minor'),
        ({'occurredOn': '2026-02-30'}, 'occurredOn'),
        ({'occurredAt': '2026-12-15T10:00'}, 'occurredAt'),
        ({'merchant': ''}, 'merchant'),
        ({'externalId': 'a' * 201}, 'externalId'),
        ({'statementLine': 'a' * 1001}, 'statementLine'),
        ({'statementLine': 'a\u0000'}, 'statementLine'),
      ])
        (
          {
            'lines': [
              _line({'lineNo': 5}),
              _line(line),
            ],
          },
          'lines[1].$field',
        ),
    ]) {
      expect(
        () => CommandCodec.decodeImport(_request(changes)),
        throwsA(
          isA<DomainError>()
              .having((e) => e.code, 'code', DomainErrorCode.invalidPayload)
              .having((e) => e.params, 'params', {'field': 'payload.$field'}),
        ),
        reason: field,
      );
    }
  });

  test('exactly 10,000 lines are an import', () {
    final request = CommandCodec.decodeImport(
      _request({
        'lines': [
          for (var i = 0; i < 10000; i++) _line({'lineNo': i}),
        ],
      }),
    );

    expect(request.lines, hasLength(10000));
  });

  group('AC-158: a line without an id of the bank', () {
    String key(ImportLine line, [int occurrence = 0]) =>
        StatementKey.of(_id, line, occurrence);
    final line = key(_read());

    test('is the same in another case and with other spaces', () {
      for (final text in ['COFFEE SHOP', ' coffee\u00a0\t shop\n']) {
        expect(key(_read(text)), line, reason: text);
      }

      // What is not a part of what it is.
      expect(
        key(
          _read('Coffee Shop', {
            'lineNo': 9,
            'merchant': 'Coffee',
            'occurredAt': '2026-12-15T10:00:00.000Z',
          }),
        ),
        line,
      );
    });

    test('is another one when anything else differs', () {
      final keys = {
        line,
        key(_read('Coffee Shop #12')),
        key(_read('CoffeeShop')),
        key(_read('Coffee Shop', {'occurredOn': '2026-12-16'})),
        key(_read('Coffee Shop', {'amount': _money(4500)})),
        key(_read(), 1),
        key(_read('Coffee Shop', {'externalId': 'x'})),
        StatementKey.of(_otherId, _read(), 0),
        // The amount and the text do not run into one another.
        key(_read('0 a', {'amount': _money(-4)})),
        key(_read('a', {'amount': _money(-40)})),
      };

      expect(keys, hasLength(10));
    });

    test('is one of the equal ones by its number', () {
      final request = CommandCodec.decodeImport(
        _request({
          'lines': [
            _line({'lineNo': 9, 'statementLine': 'COFFEE SHOP'}),
            _line({'lineNo': 4, 'statementLine': 'Tea'}),
            _line({'lineNo': 2, 'statementLine': 'Coffee  Shop'}),
          ],
        }),
      );

      expect(StatementKey.ofAll(_id, request.lines), [
        key(_read(), 1),
        key(_read('tea')),
        line,
      ]);
    });
  });

  test('a line with an id of the bank is known by it and the amount, also a '
      'few days away', () {
    final line = _read('Coffee', {'externalId': 'tx-1'});
    final key = StatementKey.of(_id, line, 0);
    ImportLine on(int day) =>
        _read('Tea', {'externalId': 'tx-1', 'occurredOn': '2026-12-$day'});

    expect(StatementKey.of(_id, on(15), 3), key);
    expect(
      [
        for (final day in [11, 12, 15, 18, 19])
          StatementKey.near(_id, on(day), 3).contains(key),
      ],
      [false, true, true, true, false],
    );
    expect(StatementKey.near(_id, _read('Coffee'), 3), isEmpty);
    expect({
      key,
      StatementKey.of(_id, on(16), 0),
      StatementKey.of(_id, _read('Coffee', {'externalId': 'tx-2'}), 0),
      StatementKey.of(
        _id,
        _read('Coffee', {'externalId': 'tx-1', 'amount': _money(-1)}),
        0,
      ),
      // Two banks can give the same one.
      StatementKey.of(_otherId, line, 0),
    }, hasLength(5));
  });

  test('an id that comes twice in a statement is no id', () {
    final lines = [
      _read('Coffee', {'lineNo': 1, 'externalId': 'tx-1'}),
      _read('Fee', {'lineNo': 2, 'externalId': 'tx-1', 'amount': _money(-1)}),
      _read('Tea', {'lineNo': 3, 'externalId': 'tx-2'}),
    ];

    final all = StatementKey.withOwnIds(lines);
    expect(all.map((line) => line.externalId), [null, null, 'tx-2']);
    expect({...all.first.toJson(), 'externalId': 'tx-1'}, lines.first.toJson());
    expect(StatementKey.ofAll(_id, lines), [
      for (final line in all) StatementKey.of(_id, line, 0),
    ]);
  });

  test('a preview is read as it was written', () {
    for (final json in [
      {
        'lines': [
          for (final (i, status) in [
            'new',
            'known',
            'duplicate',
            'hold',
          ].indexed)
            {'lineNo': i, 'status': status},
          {'lineNo': 4, 'status': 'new', 'isForReview': true},
        ],
        // Above the limit of one amount.
        'total': _money(-1000000000000001),
      },
      {
        'lines': <Object>[],
        'total': _money(0),
        'alreadyImportedAt': '2026-12-24T10:00:00.000Z',
      },
    ]) {
      expect(ImportPreview.fromJson(json).toJson(), json);
    }

    expect(
      () => ImportPreview.fromJson({
        'lines': [
          {'lineNo': 1, 'status': 'added'},
        ],
        'total': _money(0),
      }),
      throwsA(isA<DomainError>()),
    );
  });
}
