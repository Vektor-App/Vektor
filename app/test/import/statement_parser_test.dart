@TestOn('vm')
library;

import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:test/test.dart';
import 'package:vektor_app/src/import/container_unpacker.dart';
import 'package:vektor_app/src/import/signed_file.dart';
import 'package:vektor_app/src/parse/isolate_parse_runner.dart';
import 'package:vektor_app/src/parse/statement_parser.dart';
import 'package:vektor_core/vektor_core.dart';

import 'statement_contract.dart';

void main() {
  testStatements(
    IsolateParseRunner.new,
    (name) => File('test/fixtures/statements/$name').readAsBytesSync(),
  );

  test('nothing of a random table gets lost', () async {
    for (var seed = 0; seed < 600; seed++) {
      await _checkLaw(seed);
    }
  });
}

/// Every row of a random table is in the lines or in what is not read, with the
/// right amount, or it is the balance.
Future<void> _checkLaw(int seed) async {
  final random = Random(seed);
  T one<T>(List<T> of) => of[random.nextInt(of.length)];
  final separator = one(ColumnSeparator.values);
  final decimal = one(DecimalSign.values);
  final s = separator.character;
  final point = decimal == DecimalSign.comma ? ',' : '.';
  // Null: it cannot be read.
  final expected = <String, int?>{'first': 100};
  // One without an extra cell, else that would be a column without a name.
  final rows = ['2026-12-01${s}first$s"-1${point}00"'];
  final count = 1 + random.nextInt(12);
  final balanceAt = random.nextInt(2 * count);

  for (var i = 0; i < count; i++) {
    final mark = 'mark$i.';
    final minor = 1 + random.nextInt(99999);
    final plain = '-${minor ~/ 100}$point${'${minor % 100}'.padLeft(2, '0')}';
    // Without quotes too: else each quote that is not closed ends in its row.
    final amount = plain.contains(s) || random.nextBool() ? '"$plain"' : plain;
    const day = '2026-12-01';
    final (row, isRead) = one<(String, bool)>([
      ('$day$s$mark$s$amount', true),
      ('$day$s$mark$s$amount$s', true),
      ('$day$s"$mark ""x"" $s y"$s$amount', true),
      ('$day$s"$mark\n\nof two rows"$s$amount', true),
      // Quotes that nobody has closed or opened.
      ('$day$s"$mark$s$amount', true),
      ('$day$s$mark 55"$s$amount', true),
      ('$day$s"$mark" Ltd$s$amount', true),
      ('$day${s}Saldo $mark$s$amount', true),
      ('$day${s}Saldo $mark$s', false),
      ('2026-12-32$s$mark$s$amount', false),
      ('2026-12-32${s}Saldo $mark$s$amount', false),
      ('2026-12-32$s"$mark$s$amount', false),
      ('$day$s$mark$s"5-"', false),
      ('$day$s$mark$s"5$point${'00'} USD"', false),
      ('$day$s$mark$s$amount${s}more', false),
      ('Total $mark', false),
      ('$s$mark"$s', false),
    ]);
    if (one([true, false])) rows.add(one(['', '$s$s']));
    rows.add(row);
    expected[mark] = isRead ? minor : null;
    if (i == balanceAt) rows.add('${s}Saldo$s"7${point}00"');
  }

  final statement = await const StatementParser(IsolateParseRunner()).parse(
    StatementTemplate(
      fileType: StatementFileType.csv,
      header: 'Date${s}Text${s}Amount',
      encoding: TextEncoding.utf8,
      separator: separator,
      decimal: decimal,
      dateFormat: 'yyyy-MM-dd',
      date: 1,
      description: const [2],
      amount: 3,
      sign: AmountSign.minusIsExpense,
      balanceAfter: 'Saldo',
    ),
    Unpacked([
      PlainFile(
        null,
        utf8.encode(['Date${s}Text${s}Amount', ...rows].join('\n')),
      ),
    ], SignatureCheck.none),
    currency: currencies['EUR']!,
    today: LocalDate(2026, 12, 20),
  );

  final reason = 'seed $seed\n${rows.join('\n')}';
  final found = [
    for (final line in statement.lines)
      (text: line.statementLine, minor: -line.amount.minor),
    for (final line in statement.unparsed) (text: line.text, minor: null),
  ];
  final hasBalance = balanceAt < count;

  for (final MapEntry(key: mark, value: minor) in expected.entries) {
    final own = found.where((line) => line.text.contains(mark));
    expect(own.map((line) => line.minor), [minor], reason: '$mark $reason');
  }
  final taken = statement.balance == null ? 0 : 1;
  expect(taken <= (hasBalance ? 1 : 0), isTrue, reason: reason);
  expect(
    found.length + taken,
    1 + count + (hasBalance ? 1 : 0),
    reason: reason,
  );
}
