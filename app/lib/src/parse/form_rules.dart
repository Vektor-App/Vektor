import 'bank_reading.dart';

/// The rules of a template that its form can show. Any other one is written by
/// hand: its field gives null.
abstract final class FormRules {
  /// What stands right before and right after the number that is the [group].
  static ({String before, String after})? readPlace(String rule, String group) {
    final number = '(?<$group>$amountRule)';
    final at = rule.indexOf(number);
    if (at < 0) return null;

    final left = rule.substring(0, at);
    final right = rule.substring(at + number.length);
    if (left.isNotEmpty && !left.endsWith(_space) ||
        right.isNotEmpty && !right.startsWith(_space)) {
      return null;
    }

    final before = _literal(
      left.isEmpty ? '' : left.substring(0, left.length - _space.length),
    );
    final after = _literal(right.isEmpty ? '' : right.substring(_space.length));

    return before == null || after == null
        ? null
        : (before: before, after: after);
  }

  static String place(
    String group, {
    required String before,
    required String after,
  }) => [
    if (before.isNotEmpty) '${RegExp.escape(before)}$_space',
    '(?<$group>$amountRule)',
    if (after.isNotEmpty) '$_space${RegExp.escape(after)}',
  ].join();

  /// Any of these words or phrases. Empty without a rule.
  static List<String>? readWords(String? rule) {
    if (rule == null) return const [];

    final words = [for (final part in rule.split('|')) _literal(part)];

    return words.contains(null) || words.contains('')
        ? null
        : words.nonNulls.toList();
  }

  static String? words(List<String> words) =>
      words.isEmpty ? null : words.map(RegExp.escape).join('|');

  static const _space = r'\s*';

  static String? _literal(String rule) {
    final text = rule.replaceAllMapped(
      RegExp(r'\\(.)', dotAll: true),
      (match) => match[1]!,
    );

    return RegExp.escape(text) == rule ? text : null;
  }
}
