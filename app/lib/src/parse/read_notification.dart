import 'dart:typed_data';

import 'package:vektor_core/vektor_core.dart';

import 'notification_parser.dart';
import 'parse_runner.dart';

const notificationTimeout = Duration(seconds: 1);

sealed class NotificationResult {
  const NotificationResult();
}

class Recognized extends NotificationResult {
  const Recognized(this.parsed);

  final ParsedNotification parsed;
}

class Unrecognized extends NotificationResult {
  const Unrecognized();
}

/// Not about a transaction: it leaves no trace.
class Skipped extends NotificationResult {
  const Skipped();
}

/// A template that is too slow or broken recognizes nothing.
Future<NotificationResult> readNotification(
  ParseRunner runner,
  NotificationTemplate template,
  String text,
  Currency currency, {
  LocalDate? postedOn,
}) async {
  try {
    return await runner.run(
      NotificationTask(template, text, currency, postedOn: postedOn),
      notificationTimeout,
    );
  } on ParseTimeout {
    return const Unrecognized();
  } on ParseFailed {
    return const Unrecognized();
  }
}

class NotificationTask extends ParseTask<NotificationResult> {
  const NotificationTask(
    this._template,
    this._text,
    this._currency, {
    this._postedOn,
  });

  static const type = 'notification';
  static const _skipped = 'skipped';

  final NotificationTemplate _template;
  final String _text;
  final Currency _currency;
  final LocalDate? _postedOn;

  @override
  Map<String, Object?> toJson() => {
    'type': type,
    'template': _template.toJson(),
    'text': _text,
    'currency': _currency.code,
    if (_postedOn != null) 'postedOn': '$_postedOn',
  };

  @override
  NotificationResult readResult(Object? json, List<Uint8List> files) =>
      switch (json) {
        null => const Unrecognized(),
        _skipped => const Skipped(),
        _ => Recognized(ParsedNotification.fromJson(json)),
      };

  /// The result in JSON.
  static Object? perform(Map<String, Object?> json) {
    final template =
        Template.fromJson(json['template']) as NotificationTemplate;
    final text = json['text']! as String;
    final postedOn = json['postedOn'] as String?;
    if (NotificationParser.skips(template, text)) return _skipped;

    return NotificationParser.parse(
      template,
      text,
      currencies[json['currency']]!,
      postedOn: postedOn == null ? null : LocalDate.parse(postedOn),
    )?.toJson();
  }
}
