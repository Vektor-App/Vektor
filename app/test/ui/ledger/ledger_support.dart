import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vektor_app/src/ui/ledger/ledger_screen.dart';

import '../../support/app_harness.dart';
import '../pairs/pairs_support.dart';

export '../debts/debts_support.dart';
export '../pairs/pairs_support.dart';

/// Today is Dec 24, 2026.
extension LedgerHarness on AppHarness {
  /// As another device does it.
  void turnPairsOn() {
    turnOnPairs();
    server.change();
  }

  /// The command that was sent last, with its type.
  Object? get lastSent => [
    server.applied.last['type'],
    server.applied.last['payload'],
  ];

  Future<void> openLedger(
    String name, {
    Locale locale = const Locale('en'),
    Size size = const Size(390, 844),
    double textScale = 1,
  }) async {
    await openPairs(locale: locale, size: size, textScale: textScale);
    await tap(find.text(name));
    await waitFor(find.byType(LedgerScreen));
    await settle();
  }

  /// Presses a button that opens another screen.
  Future<void> open(Finder button, Type screen) async {
    await tap(button);
    await waitFor(find.byType(screen));
    await settle();
  }

  Future<void> type(String label, String text) async {
    await tester.enterText(field(label), text);
    await tester.pump();
  }
}
