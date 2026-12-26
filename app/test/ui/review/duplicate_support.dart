import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../support/app_harness.dart';
import '../entry/entry_support.dart';
import 'review_support.dart';

typedef Pair = ({String first, String later, String item});

/// A purchase of 64.00 that a phone has caught and the user has entered as well.
Pair addPair(
  AppHarness app,
  String account, {
  int firstMinor = -6400,
  int laterMinor = -6400,
  Map<String, Object?> first = const {'source': 'notification'},
  Map<String, Object?> later = const {},
  Assignment? purpose,
}) {
  final server = app.server;
  final firstId = server.addTransaction(
    account,
    firstMinor,
    at: '2026-12-22T16:40:00.000Z',
    on: '2026-12-22',
    columns: {'merchant': 'Bakery', ...first},
  );
  final laterId = server.addTransaction(
    account,
    laterMinor,
    at: '2026-12-23T10:05:00.000Z',
    on: '2026-12-23',
    columns: later,
  );

  return (
    first: firstId,
    later: laterId,
    item: server.addDuplicate(laterId, firstId, purpose: purpose),
  );
}

/// The queue with [addPair].
Future<Pair> openPair(
  AppHarness app, {
  int firstMinor = -6400,
  int laterMinor = -6400,
  Map<String, Object?> first = const {'source': 'notification'},
  Map<String, Object?> later = const {},
  Assignment? purpose,
}) async {
  final (:card, cash: _, savings: _) = await openFeed(app);
  final pair = addPair(
    app,
    card,
    firstMinor: firstMinor,
    laterMinor: laterMinor,
    first: first,
    later: later,
    purpose: purpose,
  );
  app.server.change();
  await openReviewTab(app);
  await app.waitFor(find.text('1 thing to review'));
  await app.waitFor(find.text('Merge'));

  return pair;
}

/// Every state of a pair and of a hold that the bank has not posted.
Future<void> walkPair(
  AppHarness app, {
  required Future<void> Function(String state) check,
  required Size size,
  String language = 'en',
  double textScale = 1,
  Brightness brightness = Brightness.light,
}) async {
  final server = app.server;
  final isRussian = language == 'ru';
  final card = server.addAccount(
    isRussian ? 'Карта' : 'Everyday card',
    minor: 100000,
  );
  server.editFeed = regular;
  final one = addPair(
    app,
    card,
    firstMinor: -3600,
    laterMinor: -3840,
    first: const {
      'source': 'notification',
      'status': 'hold',
      'assignment': {'type': 'largeOther'},
    },
    later: const {'source': 'statement', 'occurred_at': null},
  );
  addPair(app, card);
  final sorted = server.addTransaction(
    card,
    -30000,
    columns: {
      'kind': 'discrepancy',
      'remaining': -30000,
      'discrepancy_of_snapshot': 'one',
      'assignment': {'type': 'peopleUnexpected'},
    },
  );
  final rest = server.addTransaction(
    card,
    25000,
    columns: {
      'kind': 'discrepancy',
      'remaining': 25000,
      'discrepancy_of_snapshot': 'one',
    },
  );
  server.addToReview(rest, kind: 'discrepancy');
  expect(sorted, isNot(rest));

  await app.show(
    locale: Locale(language),
    size: size,
    textScale: textScale,
    brightness: brightness,
  );
  await app.signIn();
  await openReviewTab(app);
  // A new one each time: a used one cannot describe what has gone.
  Finder merge() => find.text(isRussian ? 'Объединить' : 'Merge');
  await app.waitFor(merge());
  await check('the pairs');

  server.commandRefusal = ('splitMismatch', const {});
  await app.tap(merge().first);
  await app.waitFor(
    find.text(
      isRussian
          ? 'Сервер отклонил запрос'
          : 'The server has refused the request',
    ),
  );
  await app.settle();
  await check('refused');
  server.commandRefusal = null;

  await app.tap(merge().first);
  await app.waitFor(find.text(isRussian ? 'Разъединить' : 'Take apart'));
  await app.settle();
  await check('merged');

  await app.tap(find.text(isRussian ? 'Это разные' : 'These are different'));
  await app.waitFor(
    find.textContaining(isRussian ? 'две операции' : 'two transactions'),
  );
  await app.settle();
  await check('different');

  server.reviewItems[one.item]!['status'] = 'waiting';
  server.transactions[one.later]!['merged_into'] = null;
  server.change();
  await app.waitFor(merge());
  await app.goOffline();
  await app.waitUntil(() => merge().evaluate().isEmpty);
  await check('offline');
}
