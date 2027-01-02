import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vektor_app/l10n/app_localizations.dart';
import 'package:vektor_app/src/ui/pairs/pairs_screen.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../support/app_harness.dart';
import '../debts/debts_support.dart';

/// Today is Dec 24, 2026.
extension PairsHarness on AppHarness {
  void turnOnPairs() => server.settings['modules'] = {
    ...server.settings['modules']! as List,
    Module.sharedExpenses.name,
  }.toList();

  /// As another device does it.
  void turnOffPairs() => server
    ..settings['modules'] = [
      for (final module in server.settings['modules']! as List)
        if (module != Module.sharedExpenses.name) module,
    ]
    ..change();

  Future<void> openPairs({
    Locale locale = const Locale('en'),
    Size size = const Size(390, 844),
    double textScale = 1,
  }) async {
    turnOnPairs();
    await openMore(locale: locale, size: size, textScale: textScale);
    await tap(find.text(lookupAppLocalizations(locale).sharedExpenses));
    await waitFor(find.byType(PairsScreen));
    await settle();
  }
}
