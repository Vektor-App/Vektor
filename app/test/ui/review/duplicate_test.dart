import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vektor_app/src/ui/history/history_screen.dart';
import 'package:vektor_app/src/ui/history/transaction_screen.dart';
import 'package:vektor_app/src/ui/refusal_block.dart';
import 'package:vektor_app/src/ui/screen_layout.dart';
import 'package:vektor_app/src/ui/tone.dart';
import 'package:vektor_app/src/ui/warning_block.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../support/app_harness.dart';
import '../entry/entry_support.dart';
import 'duplicate_support.dart';
import 'review_support.dart';

const _hold = {'source': 'notification', 'status': 'hold'};
const _line = {'source': 'statement', 'occurred_at': null};

void main() {
  Map<String, Object?> last(AppHarness app) => app.server.applied.last;
  int sent(AppHarness app) => app.server.applied.length;

  testApp('a pair: both records, and what each answer changes', (
    tester,
    app,
  ) async {
    final pair = await openPair(
      app,
      purpose: const LargeOther(),
      first: const {'source': 'notification', 'device_id': 'a'},
    );
    final (:first, :later, :item) = pair;
    expect(first, isNot(later));

    expect(find.text('Looks like the same transaction'), findsOneWidget);
    expect(find.text('Bakery'), findsOneWidget);
    expect(find.text('Card · Dec 22, 17:40'), findsOneWidget);
    expect(find.text('notification, everyday'), findsOneWidget);
    expect(find.text('Expense'), findsOneWidget);
    expect(find.text('Card · Dec 23, 11:05'), findsOneWidget);
    expect(find.text('by hand, other large'), findsOneWidget);
    expect(find.text('-64.00'), findsNWidgets(2));
    expect(find.text('counted'), findsOneWidget);
    expect(find.text('not counted yet'), findsOneWidget);
    expect(find.textContaining('counts once, as now'), findsOneWidget);
    expect(find.text('What it was for stays: other large.'), findsOneWidget);
    expect(find.textContaining('the second one counts too'), findsOneWidget);
    expect(find.textContaining('You can take it apart later'), findsOneWidget);
    // The second one is in no balance yet.
    expect(find.textContaining('in your balances already'), findsNothing);

    await app.tap(find.text('Merge'));
    await app.waitFor(find.text('-64.00: one transaction'));

    expect(last(app)['type'], 'resolveDuplicate');
    expect(last(app)['payload'], {'reviewItemId': item, 'decision': 'merge'});
    expect(find.text('Nothing to review'), findsOneWidget);
  });

  testApp('different ones: both count, there is no way back', (
    tester,
    app,
  ) async {
    final (first: _, later: _, :item) = await openPair(app);

    await app.tap(find.text('These are different'));
    await app.waitFor(find.text('-64.00: two transactions'));

    expect(last(app)['payload'], {
      'reviewItemId': item,
      'decision': 'different',
    });
    expect(
      find.text(
        'Both count. Check what each of them was for. '
        'The second one: Expense (Dec 23, 11:05).',
      ),
      findsOneWidget,
    );
    expect(find.text('Take apart'), findsNothing);
  });

  testApp('what was merged is taken apart', (tester, app) async {
    final (first: _, :later, item: _) = await openPair(app);
    await app.tap(find.text('Merge'));
    await app.waitFor(find.text('Take apart'));

    await app.tap(find.text('Take apart'));
    await app.waitFor(find.text('-64.00: two transactions'));

    expect(last(app)['type'], 'unmerge');
    expect(last(app)['payload'], {'transactionId': later});
    expect(find.text('Take apart'), findsNothing);
  });

  testApp('the second one looks like another one as well', (tester, app) async {
    final (:first, :later, item: _) = await openPair(app);
    app.server.addDuplicate(later, first);

    await app.tap(find.text('These are different').first);
    await app.waitFor(find.text('-64.00: two transactions'));

    expect(
      find.text(
        'The second one waits for your answer in the review: Expense (Dec 23, 11:05).',
      ),
      findsOneWidget,
    );
    expect(find.textContaining('Both count'), findsNothing);
  });

  for (final (name, first, later, minors, reason, amount) in [
    (
      'a hold and its posting',
      _hold,
      _line,
      (-3600, -3840),
      'First the bank held the money, then it posted it.',
      'it becomes -38.40',
    ),
    (
      'a posting and a hold that came later',
      const {'source': 'notification'},
      _hold,
      (-3840, -3600),
      'First the bank held the money, then it posted it.',
      '-38.40 stays',
    ),
    (
      'a purchase in another currency',
      const {'source': 'notification'},
      _line,
      (-5400, -5000),
      'The account, the amount and the day are the same or close.',
      'it becomes -50.00',
    ),
    (
      'an entry with a hold in it and a statement',
      const {'status': 'hold', 'own_amount': -4000, 'own_status': 'posted'},
      _line,
      (-3600, -3840),
      'First the bank held the money, then it posted it.',
      'it becomes -38.40',
    ),
    (
      'a difference that is sorted and its expense',
      const {
        'kind': 'discrepancy',
        'remaining': -30000,
        'merchant': null,
        'assignment': {'type': 'largeOther'},
      },
      const <String, Object?>{},
      (-30000, -25000),
      'The first one is a difference in the balance that you have already '
          'sorted. The second one can be what was missing.',
      'it becomes -250.00',
    ),
    (
      'two phones',
      const {'source': 'notification', 'device_id': 'a'},
      const {'source': 'notification', 'device_id': 'b'},
      (-6400, -6400),
      'Two of your phones have caught it.',
      'counts once, as now',
    ),
    (
      'two statements',
      _line,
      _line,
      (-6400, -6400),
      'The bank has written it differently in another statement.',
      'counts once, as now',
    ),
  ]) {
    testApp('why they are a pair, and the amount after it: $name', (
      tester,
      app,
    ) async {
      final (firstMinor, laterMinor) = minors;
      await openPair(
        app,
        firstMinor: firstMinor,
        laterMinor: laterMinor,
        first: first,
        later: later,
      );

      expect(find.text(reason), findsOneWidget);
      expect(find.textContaining(amount), findsOneWidget);
      expect(
        find.text('Looks like a hold and its posting'),
        reason.startsWith('First the bank') ? findsOneWidget : findsNothing,
      );
    });
  }

  testApp('a lost answer: the same question again is no error', (
    tester,
    app,
  ) async {
    await openPair(app);
    final sync = Completer<void>();
    final before = sent(app);
    app.server
      ..losesAnswerTo = 'POST /v1/commands'
      ..syncHeld = sync.future;

    await app.tap(find.text('Merge'));
    await app.waitFor(find.text('Server unavailable'));
    expect(sent(app), before + 1);

    sync.complete();
    app.server.syncHeld = null;
    app.server.change();
    await app.waitFor(find.text('-64.00: one transaction'));
    expect(find.text('Server unavailable'), findsNothing);
  });

  testApp('another device was first: its answer is told, not this one', (
    tester,
    app,
  ) async {
    final (first: _, later: _, :item) = await openPair(app);
    app.server.resolveDuplicate(item, isOne: false);

    await app.tap(find.text('Merge'));
    await app.settle();
    expect(find.byType(RefusalBlock), findsNothing);
    app.server.change();
    await app.waitFor(find.text('-64.00: already reviewed'));

    expect(
      find.text(
        'Both count. Check what each of them was for. '
        'The second one: Expense (Dec 23, 11:05).',
      ),
      findsOneWidget,
    );
    expect(find.text('The server has refused the request'), findsNothing);
  });

  testApp('another device has answered: the card is gone', (tester, app) async {
    final (first: _, later: _, :item) = await openPair(app);

    app.server
      ..resolveDuplicate(item, isOne: true)
      ..change();
    await app.waitFor(find.text('Nothing to review'));

    expect(find.text('Merge'), findsNothing);
    expect(find.textContaining('one transaction'), findsNothing);
  });

  testApp('what has moved savings is refused in words', (tester, app) async {
    await openPair(app, firstMinor: -6000, later: _line);
    app.server.commandRefusal = ('splitMismatch', const {});

    await app.tap(find.text('Merge'));
    await app.waitFor(find.text('The server has refused the request'));

    expect(
      find.textContaining('The first one, -60.00, has already moved money'),
      findsOneWidget,
    );
    expect(find.text('Merge'), findsOneWidget);

    await app.tap(find.text('Open the first one'));
    await app.waitFor(find.byType(TransactionScreen));
    expect(find.text('Bakery'), findsOneWidget);
    expect(find.text('Change what it was'), findsOneWidget);
  });

  testApp('without a connection the pair is only shown', (tester, app) async {
    await openPair(app);

    await app.goOffline();
    await app.waitFor(find.text('Server connection needed'));

    expect(find.text('Bakery'), findsOneWidget);
    expect(find.text('Merge'), findsNothing);
    expect(find.text('These are different'), findsNothing);
  });

  testApp('the second one is in no list until it is decided', (
    tester,
    app,
  ) async {
    final (:card, cash: _, savings: _) = await openFeed(app);
    addPair(app, card);
    app.server.change();
    await app.waitFor(find.byType(Badge));
    await app.tap(find.text('Card'));
    await app.waitFor(find.text('Bakery'));

    expect(find.text('Dec 22'), findsOneWidget);
    expect(find.text('Dec 23'), findsNothing);

    // The way to the answer.
    await app.tap(find.text('Open the review'));
    await app.waitFor(find.text('Merge'));
    await app.tap(find.text('These are different'));
    await app.waitFor(find.text('-64.00: two transactions'));
    await app.tap(find.byTooltip('Back'));
    await app.waitFor(find.text('Dec 23'));
    expect(find.text('Open the review'), findsNothing);
  });

  testApp('the feed says that it looks like a repeat', (tester, app) async {
    final (:card, cash: _, savings: _) = await openFeed(app);
    final pair = addPair(app, card);
    app.server
      ..editFeed = ((feed) => FeedView(
        rev: feed.rev,
        computedFor: feed.computedFor,
        current: CurrentPeriodView(
          kind: PeriodKind.regular,
          start: LocalDate(2026, 12, 15),
          balances: feed.current.balances,
          reviewCount: 1,
        ),
        canSpend: feed.canSpend,
        warnings: [
          DuplicatesWaiting([pair.item]),
        ],
      ))
      ..change();
    await app.waitFor(find.text('1 transaction looks like a repeat'));
    // It says the same.
    expect(find.text('1 thing to review'), findsNothing);

    await app.tap(find.text('Open the review'));
    await app.waitFor(find.text('Merge'));
  });

  group('an unknown one after the answer about its balance', () {
    /// The late ones are on Dec 22 and 23, the balance is of today.
    Future<void> openRest(
      AppHarness app, {
      int sorted = -30000,
      List<(int minor, Map<String, Object?> columns)> late = const [],
    }) async {
      final (:card, cash: _, savings: _) = await openFeed(app);
      final server = app.server;
      String unknown(int minor, String snapshot, {Assignment? assignment}) =>
          server.addTransaction(
            card,
            minor,
            columns: {
              'kind': 'discrepancy',
              'remaining': minor,
              'discrepancy_of_snapshot': snapshot,
              'assignment': assignment?.toJson(),
              'recorded_rev': assignment == null ? 9 : 5,
            },
          );
      unknown(sorted, 'one', assignment: const PeopleUnexpected());
      // Known to the balance, and after it.
      server
        ..addTransaction(
          card,
          sorted,
          at: '2026-12-20T10:00:00.000Z',
          on: '2026-12-20',
          columns: {'recorded_rev': 4},
        )
        ..addTransaction(
          card,
          sorted,
          at: '2026-12-24T11:59:00.000Z',
          columns: {'recorded_rev': 8},
        );
      for (final (index, (minor, columns)) in late.indexed) {
        server.addTransaction(
          card,
          minor,
          at: '2026-12-2${2 + index}T10:00:00.000Z',
          on: '2026-12-2${2 + index}',
          columns: {'recorded_rev': 8, ...columns},
        );
      }
      final rest = -sorted ~/ 6 * 5;
      server
        ..addToReview(unknown(rest, 'one'), kind: 'discrepancy')
        ..addToReview(unknown(rest, 'two'), kind: 'discrepancy')
        ..change();
      await openReviewTab(app);
      await app.waitFor(find.text('2 things to review'));
      // The other one is of a balance about which nothing was said.
      expect(find.textContaining('Forgot an'), findsOneWidget);
    }

    for (final (name, sorted, minor, story, advice) in [
      (
        'expense',
        -30000,
        -25000,
        'After you sorted the difference of 300.00, an expense of 250.00 on '
            'Dec 22 was added.',
        'delete it. Else say where the money came from',
      ),
      (
        'income',
        30000,
        25000,
        'After you sorted the difference of 300.00, an income of 250.00 on '
            'Dec 22 was added.',
        'delete it. Else say what the money was spent on',
      ),
    ]) {
      testApp('names the $name that was entered late, with a way to it', (
        tester,
        app,
      ) async {
        await openRest(app, sorted: sorted, late: [(minor, const {})]);

        expect(find.textContaining(story), findsOneWidget);
        expect(find.textContaining(advice), findsOneWidget);

        await app.tap(find.text('Open the $name'));
        await app.waitFor(find.byType(TransactionScreen));
        expect(find.text('Delete'), findsOneWidget);
      });
    }

    testApp('does not advise to delete what the bank has sent', (
      tester,
      app,
    ) async {
      await openRest(
        app,
        late: [
          (-25000, const {'source': 'notification'}),
        ],
      );

      expect(find.textContaining('an expense of 250.00'), findsOneWidget);
      expect(find.textContaining('delete it'), findsNothing);
      expect(find.text('Open the expense'), findsOneWidget);
    });

    testApp('names none of several', (tester, app) async {
      await openRest(app, late: [(-10000, const {}), (-15000, const {})]);

      expect(
        find.textContaining('expenses from before that balance were added'),
        findsOneWidget,
      );
      expect(find.text('Open the expense'), findsNothing);

      await app.tap(find.text('Open the history of the account'));
      await app.waitFor(find.byType(HistoryScreen));
      expect(find.widgetWithText(BackHeader, 'Card'), findsOneWidget);
    });

    testApp('the way to it is right under the advice', (tester, app) async {
      await openRest(app, late: [(-25000, const {})]);

      final open = tester.getRect(find.text('Open the expense'));
      expect(
        open.top,
        greaterThan(tester.getRect(find.textContaining('delete it')).bottom),
      );
      expect(
        open.bottom,
        lessThan(tester.getRect(find.textContaining('It lowers').last).top),
      );
      expect(open.left, tester.getRect(find.textContaining('delete it')).left);
    });
  });

  testApp('what the first one was for stays, not what the second was', (
    tester,
    app,
  ) async {
    await openPair(
      app,
      first: const {
        'source': 'notification',
        'assignment': {'type': 'peopleUnexpected'},
      },
      purpose: const LargeOther(),
    );

    expect(
      find.text('What it was for stays: for people / unexpected.'),
      findsOneWidget,
    );
  });

  testApp('also when that is said about its transfer', (tester, app) async {
    final (:card, cash: _, savings: _) = await openFeed(app);
    final (:first, later: _, item: _) = addPair(app, card);
    app.server
      ..addTransfer(first, const FromCushion('Repair'))
      ..change();
    await openReviewTab(app);

    await app.waitFor(find.text('What it was for stays: from the cushion.'));
  });

  for (final (name, first, later, isAnswered) in [
    ('waits, entered as everyday', 'large', 'everyday', true),
    ('waits, entered as large', 'large', 'large', false),
    ('does not wait', 'everyday', 'everyday', false),
  ]) {
    testApp('"merge" answers the question about the first one: $name', (
      tester,
      app,
    ) async {
      await openPair(
        app,
        first: {'source': 'notification', 'kind': first},
        later: {'kind': later},
      );

      expect(
        find.textContaining('the first one becomes everyday'),
        isAnswered ? findsOneWidget : findsNothing,
      );
    });
  }

  testApp('after it was taken apart both can be opened', (tester, app) async {
    await openPair(app);
    await app.tap(find.text('Merge'));
    await app.waitFor(find.text('Take apart'));
    expect(
      find.textContaining('check what each of them was for'),
      findsOneWidget,
    );

    await app.tap(find.text('Take apart'));
    await app.waitFor(find.text('Open the first one'));
    await app.tap(find.text('Open the second one'));
    await app.waitFor(find.byType(TransactionScreen));

    expect(find.text('Expense'), findsOneWidget);
  });

  testApp('the purpose is told only when there is one', (tester, app) async {
    await openPair(app, purpose: const Everyday());

    expect(find.textContaining('What it was for stays'), findsNothing);
  });

  testApp('without a connection it cannot be taken apart', (tester, app) async {
    await openPair(app);
    await app.tap(find.text('Merge'));
    await app.waitFor(find.text('Take apart'));

    await app.goOffline();
    await app.waitFor(find.text('Server connection needed'));

    expect(
      tester
          .widget<TextButton>(find.widgetWithText(TextButton, 'Take apart'))
          .enabled,
      isFalse,
    );
  });

  testApp('the answer above the edge is scrolled to, the keyboard goes on '
      'from it', (tester, app) async {
    final (:card, cash: _, savings: _) = await openFeed(app);
    addPair(app, card);
    addPair(app, card);
    addPair(app, card);
    app.server.change();
    await openReviewTab(app);
    await app.waitFor(find.text('3 things to review'));
    tester.view.physicalSize = const Size(390, 420);
    await tester.pumpAndSettle();

    await app.tap(find.text('Merge').first);
    await app.waitFor(find.text('-64.00: one transaction'));
    await tester.pumpAndSettle();

    final done = tester.getRect(find.text('-64.00: one transaction'));
    expect(done.top, greaterThanOrEqualTo(0));
    expect(done.bottom, lessThan(420));
    final focused = FocusManager.instance.primaryFocus!.rect;
    expect(focused.contains(done.center), isTrue);
    expect(focused.height, lessThan(400));
  });

  testApp('the answer is in view and read aloud', (tester, app) async {
    await openPair(app);
    final done = find.byWidgetPredicate(
      (widget) => widget is WarningBlock && widget.tone == Tone.ok,
    );

    await app.tap(find.text('Merge'));
    await app.waitFor(done);
    await tester.pumpAndSettle();

    expect(tester.getRect(done).bottom, lessThan(844));
    expect(
      find.ancestor(
        of: done,
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is Semantics && (widget.properties.liveRegion ?? false),
        ),
      ),
      findsOneWidget,
    );
  });
}
