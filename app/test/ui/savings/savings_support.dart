import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vektor_app/l10n/app_localizations.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../support/app_harness.dart';
import '../../support/forecast.dart';
import '../../support/savings.dart';

/// The ids of a user with 'Card' and, in the savings account 'Pillow', the
/// cushion, 'Summer trip' by July 1 and 'Laptop' as early as possible.
typedef SavingsIds = ({
  String card,
  String pillow,
  String cushion,
  String trip,
  String laptop,
});

SavingsIds addSavings(AppHarness app) {
  final server = app.server;
  final card = server.addAccount('Card', minor: 98020);
  final pillow = server.addAccount('Pillow', type: 'savings', minor: 345000);

  return (
    card: card,
    pillow: pillow,
    cushion: server.addPlanVersion(
      Cushion(accountId: pillow, size: euros(3000), contribution: euros(250)),
    ),
    trip: server.addPlanVersion(
      Goal(
        name: 'Summer trip',
        accountId: pillow,
        kind: GoalKind.byDate,
        target: euros(1200),
        date: LocalDate(2027, 7, 1),
      ),
    ),
    laptop: server.addPlanVersion(
      Goal(
        name: 'Laptop',
        accountId: pillow,
        kind: GoalKind.asap,
        target: euros(900),
        contribution: euros(100),
      ),
    ),
  );
}

/// 250 of the cushion and 40 of the laptop are not set aside yet, the trip is
/// not on track.
List<SavingsView> viewsOf(SavingsIds ids) => [
  savingsOf(
    ids.cushion,
    ids.pillow,
    isCushion: true,
    accumulated: 2400,
    size: 3000,
    contribution: 250,
    forecast: ForecastDates(
      usual: LocalDate(2027, 2, 15),
      cautious: LocalDate(2027, 2, 15),
    ),
  ),
  savingsOf(
    ids.trip,
    ids.pillow,
    accumulated: 750,
    size: 1200,
    date: LocalDate(2027, 7, 1),
    contribution: 112.5,
    deposited: 112.5,
    payoutsLeft: 7,
    shortfall: ContributionShortfall(
      payout: LocalDate(2027, 3, 15),
      left: euros(70),
      contribution: euros(75),
    ),
    forecast: ForecastDates(usual: LocalDate(2027, 6, 15)),
    status: SavingsStatus.notOnTrack,
  ),
  savingsOf(
    ids.laptop,
    ids.pillow,
    accumulated: 300,
    contribution: 100,
    deposited: 60,
    forecast: ForecastDates(
      usual: LocalDate(2027, 6, 15),
      cautious: LocalDate(2027, 8, 15),
    ),
  ),
];

/// The section, or with [isFeed] the first one.
Future<void> openSavings(
  AppHarness app, {
  bool isFeed = false,
  Locale locale = const Locale('en'),
  Size size = const Size(390, 844),
  double textScale = 1,
  Brightness brightness = Brightness.light,
}) async {
  app.server.editFeed ??= withForecast;
  await app.show(
    locale: locale,
    size: size,
    textScale: textScale,
    brightness: brightness,
  );
  await app.signIn();
  if (isFeed) return app.waitFor(find.byTooltip(_add(locale)));

  await app.tap(find.byIcon(Icons.shield_outlined));
  await app.waitUntil(
    () => find.byType(InkWell).evaluate().length > 5,
    reason: 'the section',
  );
  await app.settle();
}

String _add(Locale locale) => lookupAppLocalizations(locale).feedAdd;

Future<void> openPot(AppHarness app, String name) async {
  await app.tap(find.text(name));
  await app.waitFor(find.text('Accumulated'));
  await app.settle();
}
