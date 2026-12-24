import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import 'code_rules.dart' show projectFiles;

final _cardLength = RegExp(r'(?<!\d)\d{13,19}(?!\d)');

void main() {
  final found = checkFixtures('.');

  for (final place in found) {
    stderr.writeln('$place: a number that passes the Luhn check');
  }

  if (found.isNotEmpty) exitCode = 1;
}

/// Places (`path:line`) of 13–19 digit numbers that pass the Luhn check in
/// files under a `fixtures` directory.
List<String> checkFixtures(String root) {
  final found = <String>[];

  for (final path in projectFiles(root)) {
    if (!p.posix.split(p.posix.dirname(path)).contains('fixtures')) continue;

    // latin1 reads any bytes, so binary files are checked too.
    final lines = File(p.join(root, path))
        .readAsStringSync(encoding: latin1)
        .split('\n');

    for (final (index, line) in lines.indexed) {
      if (_cardLength.allMatches(line).any((m) => _passesLuhn(m[0]!))) {
        found.add('$path:${index + 1}');
      }
    }
  }

  return found;
}

bool _passesLuhn(String digits) {
  var sum = 0;

  for (var i = 0; i < digits.length; i++) {
    final digit = int.parse(digits[digits.length - 1 - i]);
    final doubled = i.isOdd ? digit * 2 : digit;
    sum += doubled > 9 ? doubled - 9 : doubled;
  }

  return sum % 10 == 0;
}
