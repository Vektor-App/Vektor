import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show Icons;
import 'package:vektor_app/l10n/app_localizations.dart';
import 'package:vektor_app/src/ui/debts/counterparty_screen.dart';
import 'package:vektor_app/src/ui/debts/debts_screen.dart';
import 'package:vektor_app/src/ui/history/became_text.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../support/app_harness.dart';

/// Today is Dec 24, 2026.
extension DebtsHarness on AppHarness {
  Object? get lastPayload => server.applied.last['payload'];

  void turnOnDebts() => server.settings['modules'] = [Module.debts.name];

  /// As another device does it.
  void turnOffDebts() => server
    ..settings['modules'] = <String>[]
    ..change();

  Future<void> openMore({
    Locale locale = const Locale('en'),
    Size size = const Size(390, 844),
    double textScale = 1,
  }) async {
    await show(locale: locale, size: size, textScale: textScale);
    await signIn();
    await tap(find.byIcon(Icons.more_horiz_rounded));
    await waitFor(find.text(lookupAppLocalizations(locale).accounts));
    await settle();
  }

  Future<void> openDebts({
    Locale locale = const Locale('en'),
    Size size = const Size(390, 844),
    double textScale = 1,
  }) async {
    turnOnDebts();
    await openMore(locale: locale, size: size, textScale: textScale);
    await tap(find.text(lookupAppLocalizations(locale).debts));
    await waitFor(find.byType(DebtsScreen));
    await settle();
  }

  Future<void> openPerson(
    String name, {
    Locale locale = const Locale('en'),
    Size size = const Size(390, 844),
    double textScale = 1,
  }) async {
    await openDebts(locale: locale, size: size, textScale: textScale);
    await tap(find.text(name));
    await waitFor(find.byType(CounterpartyScreen));
    await settle();
  }
}

/// `was → became`.
Finder became(String was, String became) => find.byWidgetPredicate(
  (widget) =>
      widget is BecameText && widget.was == was && widget.became == became,
);
