import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vektor_app/l10n/app_localizations.dart';
import 'package:vektor_app/src/ui/feed/breakdown_screen.dart';
import 'package:vektor_app/src/ui/feed/payout_road.dart';
import 'package:vektor_core/vektor_core.dart';

import '../support/app_harness.dart';
import '../support/forecast.dart';
import '../support/payout.dart';
import '../support/savings.dart';
import '../ui/review/review_support.dart';
import '../ui/savings/savings_support.dart';

/// The screens whose look is fixed, by the names of their pictures in
/// `docs/ui/screens`.
enum KeyScreen {
  feed('UC-7_Feed'),
  breakdown('UC-8_Breakdown'),
  review('UC-14_Review'),
  plan('UC-10_Plan'),
  savings('UC-6_Savings'),
  allocation('UC-9_Allocation');

  const KeyScreen(this.picture);

  final String picture;

  /// Opens it with its data, in a window of this [width] that is as high as
  /// all of it.
  Future<void> open(
    AppHarness app, {
    required double width,
    Brightness brightness = Brightness.light,
    Locale locale = const Locale('en'),
  }) async {
    final texts = lookupAppLocalizations(locale);
    WidgetsApp.debugAllowBannerOverride = false;
    await app.tester.runAsync(_loadFonts);
    _addData(app);
    await app.show(
      locale: locale,
      size: Size(width, width < 800 ? 844 : 1080),
      brightness: brightness,
    );
    await app.signIn();
    await _go(app, texts);
    await app.settle();
    await _showWhole(app.tester);
  }

  void _addData(AppHarness app) {
    final server = app.server;

    switch (this) {
      case feed || breakdown:
        final ids = addSavings(app);
        final gym = server.addPlanVersion(
          MandatoryPayment(
            name: 'Gym',
            amount: euros(40),
            frequency: const EveryPeriod(28),
            accountId: ids.card,
          ),
        );
        addWaiting(app, ids.card);
        server.editFeed = (feed) => withSavings(
          withPayments(withForecast(feed, cautious: 2300), [
            PaymentView(
              itemId: gym,
              occurrence: LocalDate(2026, 12, 28),
              amount: euros(40),
              mark: PaymentMark.unpaid,
            ),
          ]),
          viewsOf(ids),
        );
      case review:
        addWaiting(app, server.addAccount('Card', minor: 98020));
      case plan:
        final (:ids, card: _) = addPayoutPlan(server, open: true);
        server
          ..addPlanVersion(
            ExpectedIncome(
              usual: IncomeAmount(euros(2800)),
              cautious: IncomeAmount(euros(2400)),
            ),
          )
          ..editFeed = (feed) => withPayments(
            withForecast(feed),
            [
              PaymentView(
                itemId: ids.rent,
                occurrence: LocalDate(2026, 12, 27),
                amount: euros(780),
                mark: PaymentMark.unpaid,
              ),
              PaymentView(
                itemId: ids.gym,
                occurrence: LocalDate(2026, 12, 10),
                amount: euros(40),
                mark: PaymentMark.paid,
              ),
            ],
            spent: 410,
            everyday: Hint(amount: euros(940), periods: 3),
          );
      case savings:
        final ids = addSavings(app);
        server.editFeed = (feed) => withSavings(
          withForecast(feed),
          viewsOf(ids),
          reserve: ReserveView(
            accountId: ids.card,
            amount: euros(180),
            lineLeft: euros(0),
          ),
        );
      case allocation:
        // 42.50 less than the plan needs.
        addPayoutPlan(server, inflow: 2500);
    }
  }

  Future<void> _go(AppHarness app, AppLocalizations texts) async {
    switch (this) {
      case feed:
        await app.waitFor(find.byType(PayoutRoad));
      case breakdown:
        await app.waitFor(find.byType(PayoutRoad));
        await app.tap(find.text(texts.feedMadeOf).first);
        await app.waitFor(find.byType(BreakdownScreen));
        await app.waitFor(find.text('Laptop'));
      case review:
        await openReviewTab(app);
        await app.waitFor(find.text(texts.reviewEveryday));
      case plan:
        await app.tap(find.byIcon(Icons.article_outlined));
        await app.waitFor(find.text('Birthday gift'));
      case savings:
        await app.tap(find.byIcon(Icons.shield_outlined));
        await app.waitFor(find.text('Laptop'));
      case allocation:
        await app.tap(find.text(texts.payoutConfirm));
        await app.waitFor(find.text(texts.payoutReceived));
        await app.tap(find.text(texts.continueAction));
        await app.waitUntil(
          () => find.text(texts.payoutReceived).evaluate().isEmpty,
        );
        await app.tap(find.text(texts.continueAction));
        await app.waitFor(find.text(texts.payoutNoCuts));
    }
  }
}

/// Real letters and icons instead of the squares of the test font.
Future<void> _loadFonts() async {
  for (final (family, asset) in [
    ('Nunito', 'assets/fonts/Nunito.ttf'),
    ('MaterialIcons', 'fonts/MaterialIcons-Regular.otf'),
  ]) {
    await (FontLoader(family)..addFont(rootBundle.load(asset))).load();
  }
}

/// A list does not know its whole height before all of it is built.
Future<void> _showWhole(WidgetTester tester) async {
  final screen = tester.state<ScrollableState>(
    find.byType(Scrollable).hitTestable().first,
  );

  while (screen.position.maxScrollExtent > 0) {
    final Size(:width, :height) = tester.view.physicalSize;
    tester.view.physicalSize = Size(
      width,
      (height + screen.position.maxScrollExtent).ceilToDouble(),
    );
    await tester.pumpAndSettle();
  }
}
