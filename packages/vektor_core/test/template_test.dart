import 'dart:convert';

import 'package:test/test.dart';
import 'package:vektor_core/vektor_core.dart';

const _id = '3f2504e0-4f89-41d3-9a0c-0305e82c3301';

NotificationTemplate _template({
  String package = 'com.example.bank',
  String amount = r'Purchase (?<amount>[\d.,]+)',
  String? expenseIf = 'Purchase',
  String? incomeIf = 'Refund',
  String? merchant = r'at (?<merchant>.+?)\.',
  String? balance = r'Available (?<balance>[\d.,]+)',
  String? holdIf = 'on hold',
  String? skipIf = 'code',
  List<String> knownWords = const ['Achat'],
  bool merchantInAnyCase = true,
}) => NotificationTemplate(
  package: package,
  amount: amount,
  expenseIf: expenseIf,
  incomeIf: incomeIf,
  merchant: merchant,
  balance: balance,
  balanceKind: BalanceKind.posted,
  holdIf: holdIf,
  skipIf: skipIf,
  knownWords: knownWords,
  merchantInAnyCase: merchantInAnyCase,
);

Map<String, Object?> _save(Object? template, {Object? templateId}) => {
  'id': _id,
  'type': 'saveTemplate',
  'payload': {'template': template, 'templateId': ?templateId},
};

Matcher _refuses(DomainErrorCode code, Map<String, Object?> params) => throwsA(
  isA<DomainError>()
      .having((e) => e.code, 'code', code)
      .having((e) => e.params, 'params', params),
);

void main() {
  group('S-18a a template with an error', () {
    for (final (name, template, field) in [
      ('no app', _template(package: ' '), 'package'),
      ('half of a character', _template(package: 'a\uD800'), 'package'),
      // It gets into the name of a file.
      ('a path', _template(package: '../com.bank'), 'package'),
      ('one part', _template(package: 'bank'), 'package'),
      ('a line break', _template(package: 'com.bank\n'), 'package'),
      ('a direction', _template(package: 'com.\u202Ebank'), 'package'),
      ('a letter', _template(package: 'com.банк'), 'package'),
      ('a digit first', _template(package: 'com.1bank'), 'package'),
      ('a long app', _template(package: 'com.${'a' * 200}'), 'package'),
      ('no amount', _template(amount: ' '), 'amount'),
      ('not a regex', _template(amount: '(?<amount>'), 'amount'),
      ('no named group', _template(amount: r'Purchase (\d+)'), 'amount'),
      ('an escaped group', _template(amount: r'\(?<amount>\d'), 'amount'),
      ('a group in a class', _template(amount: r'[(?<amount>)]'), 'amount'),
      ('the group of another rule', _template(balance: r'(?<x>\d)'), 'balance'),
      ('merchant', _template(merchant: 'at .+'), 'merchant'),
      // An empty one would match every text.
      ('blank expenseIf', _template(expenseIf: ''), 'expenseIf'),
      ('blank skipIf', _template(skipIf: ' '), 'skipIf'),
      ('incomeIf', _template(incomeIf: '('), 'incomeIf'),
      ('holdIf', _template(holdIf: '['), 'holdIf'),
      // PostgreSQL cannot keep these.
      ('a blank word', _template(knownWords: [' ']), 'knownWords'),
      ('an empty word', _template(knownWords: ['']), 'knownWords'),
      ('a long word', _template(knownWords: ['a' * 201]), 'knownWords'),
      ('half of a character', _template(knownWords: ['a\uD800']), 'knownWords'),
      ('two words', _template(knownWords: ['Anna Sample']), 'knownWords'),
      ('a number', _template(knownWords: ['A1']), 'knownWords'),
      // It gets into the rules.
      ('a rule', _template(knownWords: ['Anna|Bank']), 'knownWords'),
      ('a dot', _template(knownWords: ['Anna.']), 'knownWords'),
      (
        'too many words',
        _template(knownWords: List.filled(51, 'a')),
        'knownWords',
      ),
      ('zero character', _template(holdIf: 'a\u0000'), 'holdIf'),
      ('half of a character', _template(holdIf: 'a\ud800'), 'holdIf'),
    ]) {
      test('$name: the field is named, and it is not saved', () {
        expect(TemplateValidator.validate(template).map((e) => e.field), [
          field,
        ]);
        expect(
          () => CommandCodec.decode(_save(template.toJson())),
          _refuses(DomainErrorCode.templateInvalid, {
            'fields': [field],
          }),
        );
      });
    }

    test('all of them at once', () {
      final template = _template(package: '', amount: '', merchant: '(');

      expect(TemplateValidator.validate(template).map((e) => e.field), [
        'package',
        'amount',
        'merchant',
      ]);
    });

    test('only the amount and the app are required', () {
      final template = NotificationTemplate(
        package: 'com.example.bank',
        amount: r'(?<amount>\d+)',
      );

      expect(TemplateValidator.validate(template), isEmpty);
      expect(template.balanceKind, BalanceKind.available);
      expect(TemplateValidator.validate(_template()), isEmpty);
    });

    test('the apps and the words that there are can be saved', () {
      expect(
        TemplateValidator.validate(
          _template(
            package: 'com.Example_1.bank2',
            knownWords: ["d'accord", 'l’or', 'top-up', 'Їжак', 'e\u0301'],
          ),
        ),
        isEmpty,
      );
    });

    test('a hostile regex is only read, not run', () {
      for (final amount in [
        '(' * 5000 + r'(?<amount>\d)' + ')' * 5000,
        r'(?<amount>(?:(?:(?:){1000}){1000}){1000})',
        r'(?<amount>(a+)+)$',
      ]) {
        final watch = Stopwatch()..start();
        TemplateValidator.validate(_template(amount: amount));
        expect(watch.elapsed, lessThan(const Duration(seconds: 1)));
      }
    });
  });

  group('SaveTemplate', () {
    test('goes through the codec', () {
      for (final templateId in [null, _id]) {
        final json = jsonDecode(
          jsonEncode(
            CommandCodec.encode(
              SaveTemplate(
                CommandId.parse(_id),
                templateId: templateId,
                template: _template(),
              ),
            ),
          ),
        ) as Map<String, Object?>;
        final command = CommandCodec.decode(json) as SaveTemplate;

        expect(json, _save(_template().toJson(), templateId: templateId));
        expect(command.templateId, templateId);
        expect(command.template.toJson(), _template().toJson());
        expect(command.offlineCapable, isFalse);
      }
    });

    test('unknown keys, kinds and too long bodies are refused', () {
      final body = _template().toJson();
      final long = 'a' * maxTemplateBytes;

      for (final (template, field) in <(Object?, String)>[
        (null, 'payload.template'),
        ({...body, 'sample': 'x'}, 'payload.template.sample'),
        ({...body, 'accountId': _id}, 'payload.template.accountId'),
        ({...body, 'kind': 'other'}, 'payload.template.kind'),
        ({...body, 'amount': 1}, 'payload.template.amount'),
        (
          {
            ...body,
            'knownWords': [1],
          },
          'payload.template.knownWords[0]',
        ),
        ({...body, 'balanceKind': 'x'}, 'payload.template.balanceKind'),
        (
          {...body, 'merchantInAnyCase': 'yes'},
          'payload.template.merchantInAnyCase',
        ),
        ({...body, 'holdIf': long}, 'payload.template'),
        // The limit is in bytes.
        (
          {...body, 'holdIf': 'ж' * (maxTemplateBytes ~/ 2)},
          'payload.template',
        ),
      ]) {
        expect(
          () => CommandCodec.decode(_save(template)),
          _refuses(DomainErrorCode.invalidPayload, {'field': field}),
          reason: field,
        );
      }
      expect(
        () => CommandCodec.decode(_save(body, templateId: 'x')),
        _refuses(DomainErrorCode.invalidPayload, {
          'field': 'payload.templateId',
        }),
      );
    });
  });

  group('TemplateExport', () {
    test('test_portable_template_has_no_personal_fields', () {
      final json = jsonDecode(
        TemplateExport.toPortable(_template()),
      ) as Map<String, Object?>;

      // Exactly these: a new field of a template needs a decision here.
      expect(json, {
        'vektorTemplate': 1,
        'kind': 'notification',
        'package': 'com.example.bank',
        'amount': r'Purchase (?<amount>[\d.,]+)',
        'expenseIf': 'Purchase',
        'incomeIf': 'Refund',
        'merchant': r'at (?<merchant>.+?)\.',
        'balance': r'Available (?<balance>[\d.,]+)',
        'balanceKind': 'posted',
        'holdIf': 'on hold',
        'skipIf': 'code',
      });
    });

    test('is read back', () {
      final template = TemplateExport.fromPortable(
        TemplateExport.toPortable(_template()),
      );

      expect(
        template.toJson(),
        _template(knownWords: [], merchantInAnyCase: false).toJson(),
      );
    });

    test('S-18b a corrupted or incompatible file is not read', () {
      final good = jsonDecode(
        TemplateExport.toPortable(_template()),
      ) as Map<String, Object?>;

      for (final (name, text) in [
        ('empty', ''),
        ('cut off', TemplateExport.toPortable(_template()).substring(0, 80)),
        ('not an object', '[]'),
        ('a newer version', jsonEncode({...good, 'vektorTemplate': 2})),
        ('no version', jsonEncode({...good}..remove('vektorTemplate'))),
        ('an unknown kind', jsonEncode({...good, 'kind': 'other'})),
        ('a sample', jsonEncode({...good, 'sample': 'secret text'})),
        (
          'words of a user',
          jsonEncode({
            ...good,
            'knownWords': ['Anna'],
          }),
        ),
        (
          'a risk that this user has not accepted',
          jsonEncode({...good, 'merchantInAnyCase': true}),
        ),
        (
          'deep in a field',
          jsonEncode(good)
              .replaceFirst('"on hold"', '${'[' * 5000}${']' * 5000}'),
        ),
        ('a wrong type', jsonEncode({...good, 'amount': 5})),
        ('a broken rule', jsonEncode({...good, 'amount': '('})),
        ('too long', jsonEncode({...good, 'holdIf': 'a' * maxTemplateBytes})),
        ('deep', '[' * 20000),
      ]) {
        expect(
          () => TemplateExport.fromPortable(text),
          throwsA(
            isA<TemplateUnreadable>().having(
              (e) => '$e',
              'text',
              'TemplateUnreadable',
            ),
          ),
          reason: name,
        );
      }
    });
  });

  test(r'\b of a rule knows the letters of every language', () {
    for (final (rule, text, found) in [
      (r'\bkauf\b', 'Kauf 5', true),
      (r'\bkauf\b', 'Verkauf 5', false),
      (r'\bоплата\b', 'Оплата: 5', true),
      (r'\bоплата\b', 'Предоплата 5', false),
      (r'\bpłatność\b', 'płatność', true),
      (r'\bpłatno\b', 'płatność', false),
      (r'\bplat\b', 'płplat', false),
      (r'a\\b', r'a\b', true),
      (r'[\b]', 'a b', false),
    ]) {
      expect(ruleRegExp(rule).hasMatch(text), found, reason: '$rule in $text');
    }
  });

  test('a rule that is not closed takes no time', () {
    for (final rule in [
      '[' * maxTemplateBytes,
      r'[\a' * (maxTemplateBytes ~/ 3),
      r'\b' * (maxTemplateBytes ~/ 2),
      '(' * maxTemplateBytes,
    ]) {
      final watch = Stopwatch()..start();
      TemplateValidator.validate(_template(amount: rule));
      expect(watch.elapsed, lessThan(const Duration(seconds: 1)));
    }
  });

  test('a parsed notification goes through JSON', () {
    final eur = currencies['EUR']!;
    for (final (parsed, json) in [
      (
        ParsedNotification(amount: Money(-2360, eur)),
        {
          'amount': {'minor': -2360, 'currency': 'EUR'},
          'isHold': false,
          'balanceKind': 'available',
        },
      ),
      (
        ParsedNotification(
          amount: Money(100, eur),
          isHold: true,
          merchant: 'Grocery store',
          balance: Money(-168420, eur),
          balanceKind: BalanceKind.posted,
        ),
        {
          'amount': {'minor': 100, 'currency': 'EUR'},
          'isHold': true,
          'merchant': 'Grocery store',
          'balance': {'minor': -168420, 'currency': 'EUR'},
          'balanceKind': 'posted',
        },
      ),
    ]) {
      expect(parsed.toJson(), json);
      expect(ParsedNotification.fromJson(json).toJson(), json);
    }
  });
}
