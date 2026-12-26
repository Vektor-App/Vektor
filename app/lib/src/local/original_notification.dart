import 'dart:convert';

import 'package:crypto/crypto.dart';

/// Older texts are deleted (AC-175).
const originalsKeptDays = 90;

/// A caught notification as it was. It never leaves this device.
class OriginalNotification {
  const OriginalNotification({
    required this.sourceRef,
    required this.package,
    required this.key,
    required this.text,
    required this.postedAt,
    required this.isRecognized,
    this.isSummary,
  });

  /// What was recorded from it has the same one.
  final String sourceRef;
  final String package;
  final String key;
  final String text;

  /// UTC.
  final DateTime postedAt;

  /// Whether an amount was found in it.
  final bool isRecognized;

  /// Of a group. Null: not known.
  final bool? isSummary;

  OriginalNotification recognized() => OriginalNotification(
    sourceRef: sourceRef,
    package: package,
    key: key,
    text: text,
    postedAt: postedAt,
    isRecognized: true,
    isSummary: isSummary,
  );

  /// Of the [text] or the [key].
  static String hashOf(String value) => '${sha256.convert(utf8.encode(value))}';
}
