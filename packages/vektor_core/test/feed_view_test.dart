import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';
import 'package:vektor_core/vektor_core.dart';

import 'full_feed.dart';

Map<String, Object?> _eur(int minor) => {'minor': minor, 'currency': 'EUR'};

/// The fields of the first version.
Map<String, Object?> _first() => {
  'rev': 7,
  'computedFor': '2026-12-24',
  'current': <String, Object?>{},
  'canSpend': {'untilPayout': _eur(-5)},
};

void main() {
  test('FeedView keeps its JSON form', () {
    final feed = FeedView.fromJson(jsonDecode(jsonEncode(fullFeed())));

    expect(jsonDecode(jsonEncode(feed.toJson())), fullFeed());
    expect(
      feed.current.balances.single.asOf,
      DateTime.utc(2026, 12, 20, 22, 59, 59),
    );
  });

  test('the feed of the tests has every field', () {
    final feed = fullFeed();

    for (final (file, view, json) in [
      ('feed_view', 'FeedView', feed),
      ('feed_view', 'CurrentPeriodView', feed['current']! as Map),
      (
        'feed_view',
        'BalanceView',
        ((feed['current']! as Map)['balances'] as List).single as Map,
      ),
      ('can_spend_view', 'CanSpendView', feed['canSpend']! as Map),
    ]) {
      final code = File('lib/src/feed_view/$file.dart').readAsStringSync();
      final reader = code.split('factory $view.fromJson(')[1].split(';')[0];
      final names = RegExp(r"fields\.\w+\(\s*'(\w+)'")
          .allMatches(reader)
          .map((match) => match[1]);

      expect(json.keys, unorderedEquals(names), reason: view);
    }
  });

  test('#129 a server of an older version does not send the first balance', () {
    final json = fullFeed();
    final balance = ((json['current']! as Map)['balances'] as List).single;
    (balance as Map).remove('firstAt');

    expect(FeedView.fromJson(json).current.balances.single.firstAt, isNull);
  });

  test('a list or a block that is missing is empty', () {
    final feed = FeedView.fromJson(_first());

    expect(feed.payouts, isEmpty);
    expect(feed.savings, isEmpty);
    expect(feed.warnings, isEmpty);
    expect(feed.suggestions, isEmpty);
    expect(feed.layers, isEmpty);
    expect(feed.hints.everyday.amount, isNull);
    expect(feed.hints.line.periods, 0);
    expect(feed.hints.cushionSize, isNull);
    expect(feed.current.start, isNull);
    expect(feed.current.balances, isEmpty);
    expect(feed.current.reviewCount, 0);
    expect(feed.current.everydaySpent, isNull);
    expect(feed.current.everydayLeft, isNull);
    expect(feed.current.payments, isEmpty);
    expect(feed.canSpend.terms, isEmpty);
    expect(feed.canSpend.nextExpectedPayout, isNull);
    expect(feed.canSpend.delayed, isFalse);
  });

  test('fields and types of a newer server are skipped', () {
    final json = fullFeed();
    json['rockets'] = [1];
    (json['warnings']! as List<Object?>).insert(0, {'type': 'rocket'});
    final savings = json['savings']! as List<Object?>;
    savings.insert(0, <String, Object>{
      ...savings.first! as Map<String, Object>,
      'status': 'rocket',
    });
    (json['suggestions']! as List<Object?>).insert(0, {'type': 'rocket'});
    final payments = (json['current']! as Map)['payments'] as List<Object?>;
    payments.insert(0, <String, Object>{
      ...payments.first! as Map<String, Object>,
      'mark': 'rocket',
    });
    ((json['canSpend']! as Map<String, Object?>)['terms']! as List<Object?>)
        .insert(0, {'kind': 'rockets', 'amount': _eur(1), 'items': <int>[]});
    final payout =
        (json['payouts']! as List<Object?>).single! as Map<String, Object?>;
    payout['rockets'] = 1;
    (payout['deductions']! as List<Object?>).insert(0, {
      'kind': 'rockets',
      'amount': _eur(1),
      'items': <int>[],
    });
    (payout['marks']! as List<Object?>).insert(0, {'type': 'rocket'});

    expect(FeedView.fromJson(json).toJson(), fullFeed());
  });

  test('the dates of a goal keep their JSON form', () {
    for (final json in [
      <String, Object?>{},
      {
        'before': {'usual': '2027-03-15'},
        'after': {'usual': '2027-03-15', 'cautious': '2027-04-15'},
      },
      {'after': <String, Object?>{}},
    ]) {
      expect(GoalDates.fromJson(json).toJson(), json);
    }
  });

  test('a sum above the limit of one amount can be read', () {
    final json = _first();
    json['canSpend'] = {'untilPayout': _eur(9000000000000000)};

    expect(
      FeedView.fromJson(json).canSpend.untilPayout.minor,
      9000000000000000,
    );
  });

  test('perDay counts today and rounds down', () {
    CanSpendView of(int minor, {bool delayed = false, LocalDate? payout}) =>
        CanSpendView(
          untilPayout: Money(minor, currencies['EUR']!),
          nextExpectedPayout: payout ?? LocalDate(2027, 1, 1),
          delayed: delayed,
        );
    final today = LocalDate(2026, 12, 27);

    // AC-13: 5 days are left.
    expect(of(40000).perDay(today)?.minor, 8000);
    expect(of(40004).perDay(today)?.minor, 8000);
    expect(of(-40001).perDay(today)?.minor, -8001);
    expect(of(40000).perDay(LocalDate(2026, 12, 31))?.minor, 40000);

    // On the payout day, after it, when it is late and without a schedule.
    expect(of(40000).perDay(LocalDate(2027, 1, 1)), isNull);
    expect(of(40000).perDay(LocalDate(2027, 1, 2)), isNull);
    expect(of(40000, delayed: true).perDay(today), isNull);
    expect(
      CanSpendView(untilPayout: Money(1, currencies['EUR']!)).perDay(today),
      isNull,
    );

    // The change of the clock in spring does not make a day shorter.
    expect(
      of(
        3000,
        payout: LocalDate(2027, 3, 29),
      ).perDay(LocalDate(2027, 3, 27))?.minor,
      1500,
    );
  });

  test('a batch carries the feed', () {
    final json = {
      'rev': 7,
      'changes': <Object?>[],
      'hasMore': false,
      'feed': fullFeed(),
    };

    expect(SyncBatch.fromJson(json).toJson(), json);
  });
}
