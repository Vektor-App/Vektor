/// Whether two texts of one moment can be about one payment: a notification and
/// the summary of its group, which has the same lines, alone or after a title.
/// In doubt they can.
bool canBeSamePayment(String a, String b) => _covers(a, b) || _covers(b, a);

/// Every line of [text] after its title is in [all], whole or after something
/// that is not a part of it: `Shop` is not `Shopville`, 5.00 is not 15.00.
bool _covers(String all, String text) {
  final (_, lines) = _read(all);
  final (title, wanted) = _read(text);

  return wanted.every(
    (wanted) => lines.any((line) {
      if (!line.endsWith(wanted)) return false;

      final before = line.substring(0, line.length - wanted.length);

      return before.isEmpty ||
          before.trim() == title ||
          _separator.hasMatch(before);
    }),
  );
}

final _separator = RegExp(r'(?:[:|•—–]\s*|\s-\s|\s{2,})$');

/// The title is the first line of several.
(String? title, List<String> lines) _read(String text) {
  final lines = text.split('\n');

  return lines.length == 1 ? (null, lines) : (lines.first, lines.sublist(1));
}
