import 'dart:typed_data';

import 'package:vektor_core/vektor_core.dart';

import 'bank_reading.dart';
import 'notification_parser.dart';
import 'parse_runner.dart';
import 'template_draft.dart';

const previewTimeout = Duration(seconds: 1);

/// Why a template does not read a text.
enum UnreadReason {
  /// The template says so: a text with a code.
  skipped,
  tooLong,

  /// The money has not moved, or may not.
  notDone,
  noAmount,
  unknownWords,

  /// Or a picture that is not a letter.
  otherNumbers,
  otherCurrency,

  /// An expense or an income.
  noSign,

  /// One word says the one, another word the other.
  contradiction,
  unclear,

  /// A rule takes longer than anybody waits.
  tooSlow,
}

/// The name in a sample, and the template that reads every name in its place.
typedef ShopMark = ({String name, NotificationTemplate template});

/// What a template makes of a sample. Never leaves the device.
class SamplePreview {
  const SamplePreview({
    required this.text,
    this.parsed,
    this.reason,
    this.word,
    this.expense,
    this.income,
    this.words = const [],
    this.marks = const [],
    this.shop,
  });

  factory SamplePreview.fromJson(Object? json) {
    final fields = json! as Map<String, Object?>;

    return SamplePreview(
      text: fields['text']! as String,
      parsed: switch (fields['parsed']) {
        null => null,
        final parsed => ParsedNotification.fromJson(parsed),
      },
      reason: switch (fields['reason']) {
        null => null,
        final name => UnreadReason.values.byName(name as String),
      },
      word: fields['word'] as String?,
      expense: fields['expense'] as String?,
      income: fields['income'] as String?,
      words: [...(fields['words']! as List).cast<String>()],
      marks: [
        for (final mark in (fields['marks']! as List).cast<List<Object?>>())
          (start: mark[0]! as int, end: mark[1]! as int),
      ],
      shop: switch (fields['shop']) {
        {'name': final String name, 'template': final template} => (
          name: name,
          template: Template.fromJson(template) as NotificationTemplate,
        ),
        _ => null,
      },
    );
  }

  /// As the rules see it: the [marks] are of this text.
  final String text;
  final ParsedNotification? parsed;

  /// Null when it is read.
  final UnreadReason? reason;

  /// The user will enter such a transaction by hand. Not when there is none.
  bool get isUnread => switch (reason) {
    null || UnreadReason.skipped || UnreadReason.notDone => false,
    _ => true,
  };

  /// The one of [UnreadReason.notDone], or its beginning.
  final String? word;

  /// The words of an [UnreadReason.contradiction].
  final String? expense;
  final String? income;

  /// What the user can explain, each once: the words that are not known, or
  /// without a sign those that say nothing of the money.
  final List<String> words;

  /// The amount, the shop and the balance, in the order of the text.
  final List<Span> marks;

  /// When some of the unknown [words] can be the name of a shop.
  final ShopMark? shop;

  Map<String, Object?> toJson() => {
    'text': text,
    'parsed': ?parsed?.toJson(),
    'reason': ?reason?.name,
    'word': ?word,
    'expense': ?expense,
    'income': ?income,
    'words': words,
    'marks': [
      for (final (:start, :end) in marks) [start, end],
    ],
    if (shop case (:final name, :final template))
      'shop': {'name': name, 'template': template.toJson()},
  };
}

SamplePreview previewSample(
  NotificationTemplate template,
  String text,
  List<Currency> currencies,
) => NotificationParser.preview(template, text, currencies);

/// Of each of the [samples]. Of a template that is too slow for one of them, that
/// one says so.
Future<List<SamplePreview>> previewSamples(
  ParseRunner runner,
  NotificationTemplate template,
  List<String> samples,
  List<Currency> currencies,
) => Future.wait([
  for (final sample in samples) _preview(runner, template, sample, currencies),
]);

Future<SamplePreview> _preview(
  ParseRunner runner,
  NotificationTemplate template,
  String sample,
  List<Currency> currencies,
) async {
  try {
    return await runner.run(
      PreviewTask(template, sample, currencies),
      previewTimeout,
    );
  } on ParseTimeout {
    return SamplePreview(text: sample, reason: UnreadReason.tooSlow);
  } on ParseFailed {
    return SamplePreview(text: sample, reason: UnreadReason.unclear);
  }
}

class PreviewTask extends ParseTask<SamplePreview> {
  const PreviewTask(this._template, this._text, this._currencies);

  static const type = 'preview';

  final NotificationTemplate _template;
  final String _text;
  final List<Currency> _currencies;

  @override
  Map<String, Object?> toJson() => {
    'type': type,
    'template': _template.toJson(),
    'text': _text,
    'currencies': [for (final currency in _currencies) currency.code],
  };

  @override
  SamplePreview readResult(Object? json, List<Uint8List> files) =>
      SamplePreview.fromJson(json);

  /// The result in JSON.
  static Object? perform(Map<String, Object?> json) => previewSample(
    Template.fromJson(json['template']) as NotificationTemplate,
    json['text']! as String,
    [
      for (final code in (json['currencies']! as List).cast<String>())
        currencies[code]!,
    ],
  ).toJson();
}

/// The template that a text gives by itself.
class DraftTask extends ParseTask<NotificationTemplate> {
  const DraftTask(this._text, {required this._package});

  static const type = 'draft';

  final String _text;
  final String _package;

  @override
  Map<String, Object?> toJson() => {
    'type': type,
    'text': _text,
    'package': _package,
  };

  @override
  NotificationTemplate readResult(Object? json, List<Uint8List> files) =>
      Template.fromJson(json) as NotificationTemplate;

  /// The result in JSON.
  static Object? perform(Map<String, Object?> json) => TemplateDraft.fromText(
    json['text']! as String,
    package: json['package']! as String,
  ).toJson();
}
