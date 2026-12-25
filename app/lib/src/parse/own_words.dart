import 'package:vektor_core/vektor_core.dart';

import 'bank_words.dart';
import 'form_rules.dart';

/// What a word that the user has explained says of the money.
enum WordMeaning { expense, income, nothing }

typedef OwnWord = ({String text, WordMeaning meaning});

/// The words of a bank that the user has explained: each one is a known word of
/// the template, and one that says something of the money is also at the end of
/// `expenseIf` or `incomeIf`. Any of them can be a name, so they do not go to
/// another user.
abstract final class OwnWords {
  static List<OwnWord> of(NotificationTemplate template) {
    final expense = _split(template, template.expenseIf).words;
    final income = _split(template, template.incomeIf).words;

    return [
      for (final word in template.knownWords)
        (
          text: word,
          meaning: expense.contains(word)
              ? WordMeaning.expense
              : income.contains(word)
              ? WordMeaning.income
              : WordMeaning.nothing,
        ),
    ];
  }

  /// Those that are in the [text].
  static List<OwnWord> inText(NotificationTemplate template, String text) => [
    for (final word in of(template))
      if (_has(text, word.text)) word,
  ];

  /// A word that is there already gets another [meaning].
  static NotificationTemplate add(
    NotificationTemplate template,
    String word,
    WordMeaning meaning,
  ) => _with(template, [
    for (final other in of(template))
      if (!_isSame(other.text, word)) other,
    (text: word, meaning: meaning),
  ]);

  static NotificationTemplate remove(
    NotificationTemplate template,
    String word,
  ) => _with(template, [
    for (final other in of(template))
      if (!_isSame(other.text, word)) other,
  ]);

  /// For another user: also without them in the lists of words that are written
  /// by hand. Where one stays, [leftIn] names it.
  static NotificationTemplate without(NotificationTemplate template) {
    final clean = _with(template, const []);
    final own = _ofUser(template);

    String? withoutOwn(String? rule) => switch (FormRules.readWords(rule)) {
      null || [] => rule,
      final words => FormRules.words([
        for (final word in words)
          if (!own.any((own) => _has(word, own))) word,
      ]),
    };

    return copyTemplate(clean, {
      'expenseIf': withoutOwn(clean.expenseIf),
      'incomeIf': withoutOwn(clean.incomeIf),
      'holdIf': withoutOwn(clean.holdIf),
      'skipIf': withoutOwn(clean.skipIf),
    });
  }

  /// The first own word [of] a template that is still in a rule of the
  /// [portable] one. What the rules of the app say is nobody's name.
  static String? leftIn(
    NotificationTemplate portable, {
    required NotificationTemplate of,
  }) {
    final rules = [
      for (final rule in [
        portable.amount,
        portable.expenseIf,
        portable.incomeIf,
        portable.merchant,
        portable.balance,
        portable.holdIf,
        portable.skipIf,
      ].nonNulls)
        // `\b` is not a letter, `\.` is a dot.
        rule
            .replaceAll(expenseRule, ' ')
            .replaceAll(incomeRule, ' ')
            .replaceAllMapped(
              RegExp(r'\\(.)', dotAll: true),
              (match) =>
                  RegExp('[A-Za-z0-9]').hasMatch(match[1]!) ? ' ' : match[1]!,
            ),
    ];

    return _ofUser(of)
        .where((word) => rules.any((rule) => _has(rule, word)))
        .firstOrNull;
  }

  /// A word that the app knows itself is nobody's name.
  static List<String> _ofUser(NotificationTemplate template) => [
    for (final word in template.knownWords)
      if (!bankWords.containsKey(word.toLowerCase())) word,
  ];

  static bool _has(String text, String word) => RegExp(
    '(?<![\\p{L}\\p{M}])${RegExp.escape(word)}(?![\\p{L}\\p{M}])',
    caseSensitive: false,
    unicode: true,
  ).hasMatch(text);

  static NotificationTemplate _with(
    NotificationTemplate template,
    List<OwnWord> words,
  ) {
    var expense = _split(template, template.expenseIf).rule;
    var income = _split(template, template.incomeIf).rule;
    // One of them alone would leave the other sign to nobody.
    if (words.any((word) => word.meaning != WordMeaning.nothing)) {
      expense ??= expenseRule;
      income ??= incomeRule;
    }

    return copyTemplate(template, {
      'expenseIf': _join(expense, words, WordMeaning.expense),
      'incomeIf': _join(income, words, WordMeaning.income),
      'knownWords': [for (final word in words) word.text],
    });
  }

  static String? _join(String? rule, List<OwnWord> words, WordMeaning meaning) {
    final own = [
      for (final word in words)
        if (word.meaning == meaning) word.text,
    ];

    return own.isEmpty ? rule : '$rule|\\b(?:${own.join('|')})\\b';
  }

  /// The own words at the end of a [rule]. Any other one there is a part of the
  /// rule: somebody has written it.
  static ({String? rule, List<String> words}) _split(
    NotificationTemplate template,
    String? rule,
  ) {
    final match = rule == null ? null : _own.firstMatch(rule);
    if (match == null) return (rule: rule, words: const []);

    final all = match[1]!.split('|');
    final others = [
      for (final word in all)
        if (!template.knownWords.any((known) => _isSame(known, word))) word,
    ];
    final before = rule!.substring(0, match.start);

    return (
      rule: others.isEmpty ? before : '$before|\\b(?:${others.join('|')})\\b',
      words: [
        for (final word in all)
          if (!others.contains(word)) word,
      ],
    );
  }

  static final _own = RegExp(
    r"(?<=.)\|\\b\(\?:([\p{L}\p{M}'’|-]+)\)\\b$",
    unicode: true,
  );

  static bool _isSame(String a, String b) => a.toLowerCase() == b.toLowerCase();
}

/// With these [fields] of its JSON. Null takes one away.
NotificationTemplate copyTemplate(
  NotificationTemplate template,
  Map<String, Object?> fields,
) =>
    Template.fromJson({...template.toJson(), ...fields})
        as NotificationTemplate;
