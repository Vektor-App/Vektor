import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vektor_app/l10n/app_localizations.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../support/app_harness.dart';
import '../../support/broken_words.dart';
import '../../support/forecast.dart';
import '../plan/plan_support.dart';

/// This period is from November 15 on, the next payout is on January 15.
void main() {
  late String reserveItem;

  /// 180 of the line and 100 of the reserve cover the expense for the vet.
  Future<String> openWithReserve(
    AppHarness app, {
    Locale locale = const Locale('en'),
    Size size = const Size(390, 844),
    double textScale = 1,
    num amount = 80,
    num? line = 300,
    bool hasHistory = true,
  }) => openPlan(
    app,
    locale: locale,
    size: size,
    textScale: textScale,
    plan: (card) {
      final server = app.server;
      reserveItem = server.addPlanVersion(ReserveAccount(card));
      server
        ..addAccount('Cash')
        ..addPlanVersion(PeopleLine(euros(300)));
      if (!hasHistory) {
        server.editFeed = (feed) => withPlan(
          withForecast(feed),
          reserve: ReserveView(
            accountId: card,
            amount: euros(amount),
            line: line == null ? null : euros(line),
            lineLeft: euros(line ?? 0),
          ),
        );

        return;
      }

      final vet = server.addTransaction(
        card,
        -45000,
        at: '2026-12-19T10:00:00.000Z',
        on: '2026-12-19',
        columns: {
          'merchant': 'Vet',
          'assignment': const PeopleUnexpected().toJson(),
        },
      );
      final first = server.addClosedPeriod('2026-09-15', '2026-10-15');
      final second = server.addClosedPeriod('2026-10-15', '2026-11-15');
      server
        ..addReserveEntry(
          'replenish',
          12000,
          at: '2026-10-15T10:00:00.000Z',
          periodId: first,
        )
        ..addReserveEntry(
          'correction',
          2000,
          at: '2026-10-22T10:00:00.000Z',
          periodId: first,
        )
        ..addReserveEntry(
          'consume',
          -5000,
          at: '2026-11-14T10:00:00.000Z',
          periodId: second,
        )
        ..addReserveEntry(
          'replenish',
          9000,
          at: '2026-11-15T10:00:00.000Z',
          periodId: second,
        )
        ..editFeed = (feed) => withPlan(
          withForecast(feed),
          reserve: ReserveView(
            accountId: card,
            amount: euros(amount),
            line: line == null ? null : euros(line),
            lineLeft: euros(0),
            expenses: [
              CoveredExpense(
                transactionId: vet,
                byLine: euros(300),
                byReserve: euros(100),
              ),
            ],
          ),
          terms: [
            CanSpendTerm(
              kind: CanSpendTermKind.reserve,
              amount: euros(-amount),
              items: [CanSpendItem(id: card, amount: euros(-amount))],
            ),
          ],
        );
    },
  );

  Future<void> openReserve(
    AppHarness app, {
    String title = 'Contingency reserve',
    String amount = 'In the reserve',
  }) async {
    await app.tap(find.text(title));
    await app.waitFor(find.text(amount));
    await app.settle();
  }

  testApp('S-6e what each expense was covered from is seen', (
    tester,
    app,
  ) async {
    await openWithReserve(app);
    await openReserve(app);

    expect(find.text('80.00'), findsOneWidget);
    expect(find.text('On Card, not part of “can spend”'), findsOneWidget);
    expect(find.text('300.00'), findsOneWidget);
    expect(find.text('0.00'), findsOneWidget);
    // AC-61 and AC-188.
    expect(find.text('Vet'), findsOneWidget);
    expect(find.text('-450.00'), findsOneWidget);
    expect(
      find.text(
        'Dec 19, from the line 300.00, from the reserve 100.00, '
        'not covered 50.00',
      ),
      findsOneWidget,
    );
  });

  testApp('the history of the reserve, the last entry first', (
    tester,
    app,
  ) async {
    await openWithReserve(app);
    await openReserve(app);

    final titles = [
      'Rest of Oct 15 – Nov 14',
      'Not covered by the line',
      'Correction of a closed period',
      'Rest of Sep 15 – Oct 14',
    ];
    final tops = [
      for (final title in titles) tester.getTopLeft(find.text(title)).dy,
    ];
    expect(tops, [...tops]..sort());
    for (final amount in ['+90.00', '-50.00', '+20.00', '+120.00']) {
      expect(find.text(amount), findsOneWidget);
    }
    expect(find.text('Nov 15'), findsOneWidget);
    expect(
      find.text('120.00 \uFFFC 140.00', findRichText: true),
      findsOneWidget,
    );
  });

  testApp('an empty reserve says how it fills', (tester, app) async {
    await openWithReserve(app, amount: 0, hasHistory: false);
    await openReserve(app);

    expect(find.text('0.00'), findsOneWidget);
    expect(find.text('It fills by itself'), findsOneWidget);
    expect(find.text('History'), findsNothing);
  });

  testApp('a line that does not count yet says when it does', (
    tester,
    app,
  ) async {
    await openWithReserve(app, amount: 0, line: null, hasHistory: false);
    expect(find.text('It counts from the next payout on.'), findsOneWidget);
    await openReserve(app);
    expect(find.text('It counts from the next payout on.'), findsOneWidget);
  });

  testApp('the account changes with a reason', (tester, app) async {
    await openWithReserve(app);
    await openReserve(app);
    await app.tap(find.text('Change the account'));
    await app.waitFor(find.text('Keep the reserve on'));
    expect(find.text('Nothing has changed yet.'), findsOneWidget);
    await app.tap(choiceOf('Keep the reserve on'));
    await tester.pumpAndSettle();
    await app.tap(find.text('Cash'));
    await tester.pumpAndSettle();
    expect(find.text('Write the reason.'), findsOneWidget);
    await type(app, {'Reason': 'Closer'});
    await app.submit();

    await app.waitFor(find.text('Change the account'));
    expect(payloadOf(app), {
      'itemId': reserveItem,
      'data': ReserveAccount(app.server.accounts.keys.last).toJson(),
      'effectiveFrom': '2026-12-24',
      'reason': 'Closer',
    });
  });

  for (final language in ['en', 'ru', 'uk']) {
    testApp('no word is broken in the reserve: $language, 320, x2', (
      tester,
      app,
    ) async {
      await loadNunito(tester);
      await openWithReserve(
        app,
        locale: Locale(language),
        size: const Size(320, 568),
        textScale: 2,
        amount: 9999999999.99,
      );
      final texts = lookupAppLocalizations(Locale(language));
      await openReserve(
        app,
        title: texts.breakdownReserve,
        amount: texts.reserveIn,
      );

      expect(brokenWords(tester), isEmpty);
      expect(tester.takeException(), isNull);
    });
  }
}
