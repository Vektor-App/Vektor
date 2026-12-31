import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vektor_app/l10n/app_localizations.dart';
import 'package:vektor_app/src/ui/main_screen.dart';
import 'package:vektor_app/src/ui/more/sign_out_screen.dart';

import '../support/app_harness.dart';
import '../support/broken_words.dart';

/// A file of its own: the real letters stay loaded for the tests after it, and
/// the contrast guideline of the other screens measures them wrongly.
void main() {
  for (final language in ['ru', 'uk']) {
    testApp(
      'no word of the sign-out is broken on a small phone in a large font, '
      '$language',
      (tester, app) async {
        await loadNunito(tester);
        await app.show(
          locale: Locale(language),
          size: const Size(320, 2400),
          textScale: 2,
        );
        await app.signIn();
        final context = tester.element(find.byType(MainScreen));
        unawaited(
          Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => const SignOutScreen(count: 5),
            ),
          ),
        );
        await app.waitFor(
          find.text(lookupAppLocalizations(Locale(language)).signOutUnsent(5)),
        );

        expect(brokenWords(tester), isEmpty);
      },
    );
  }
}
