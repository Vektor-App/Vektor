import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vektor_app/l10n/app_localizations.dart';
import 'package:vektor_app/src/ui/auth/sign_in_screen.dart';
import 'package:vektor_app/src/ui/data/data_screen.dart';
import 'package:vektor_app/src/ui/data/delete_me_screen.dart';
import 'package:vektor_app/src/ui/main_screen.dart';
import 'package:vektor_core/testing.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../support/app_harness.dart';
import '../../support/broken_words.dart';
import '../../support/contrast.dart';

/// A record that the server does not have.
Future<void> _keepRefused(WidgetTester tester, AppHarness app) =>
    tester.runAsync<void>(() async {
      final command = UpdateSettings(CommandId.random(SeededRandomSource(5)));
      await app.session.db.enqueue(command);
      await app.session.db.markFailed(
        command.id,
        const DomainError(DomainErrorCode.notFound),
      );
    });

/// A file of its own: the real letters stay loaded for the tests after it, and
/// the contrast guideline of the other screens measures them wrongly.
void main() {
  for (final language in ['en', 'ru', 'uk']) {
    testApp('no word is broken on a small phone in a large font, $language', (
      tester,
      app,
    ) async {
      await loadNunito(tester);
      final texts = lookupAppLocalizations(Locale(language));
      app.server.settings['language'] = language;
      await app.show(
        locale: Locale(language),
        size: const Size(320, 640),
        textScale: 2,
      );
      await app.signIn();
      await _keepRefused(tester, app);
      final context = tester.element(find.byType(MainScreen));
      unawaited(
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => DataScreen(session: app.session),
          ),
        ),
      );
      await app.waitFor(find.byType(DataScreen));
      expect(brokenWords(tester), isEmpty);

      final answer = Completer<void>();
      app.server.before = (request) async {
        if (request.endsWith('/export')) await answer.future;
      };
      await app.tap(find.byType(TextButton).first);
      await app.waitFor(find.byType(LinearProgressIndicator));
      expect(brokenWords(tester), isEmpty);
      answer.complete();
      await app.waitUntil(
        () => find.byType(LinearProgressIndicator).evaluate().isEmpty,
      );
      expect(brokenWords(tester), isEmpty);

      await app.tap(find.byType(TextButton).last);
      await app.waitFor(find.byType(DeleteMeScreen));
      expect(brokenWords(tester), isEmpty);
      await tester.enterText(find.byType(TextField), 'wrong horse');
      await tester.pump();
      await app.submit();
      await app.waitUntil(() => app.isTypingIn(texts.signInPassword));
      expect(brokenWords(tester), isEmpty);
      // The message is seen, also above a keyboard.
      final error = find.textContaining(texts.dataDeleteWrong);
      expect(tester.getRect(error).bottom, lessThanOrEqualTo(640));
      expect(tester.takeException(), isNull);

      await tester.enterText(find.byType(TextField), password);
      await tester.pump();
      await app.submit();
      await app.waitUntil(
        () => find.byType(SignInScreen).evaluate().isNotEmpty,
      );
      expect(brokenWords(tester), isEmpty);
    });
  }

  for (final brightness in Brightness.values) {
    testApp('every text can be read, ${brightness.name}', (tester, app) async {
      await loadNunito(tester);
      // Nothing is scrolled away.
      await app.show(brightness: brightness, size: const Size(390, 1400));
      await app.signIn();
      await _keepRefused(tester, app);
      unawaited(
        Navigator.of(tester.element(find.byType(MainScreen))).push(
          MaterialPageRoute<void>(
            builder: (_) => DataScreen(session: app.session),
          ),
        ),
      );
      await app.waitFor(find.byType(DataScreen));

      await app.tap(find.text('Export to a file'));
      await app.waitFor(find.text('The file is saved'));
      await tester.pump(const Duration(seconds: 1));
      await expectTextsReadable(tester, reason: 'data');

      await app.tap(find.text('Delete your Vektor account'));
      await app.waitFor(find.byType(DeleteMeScreen));
      await tester.enterText(find.byType(TextField), 'wrong horse');
      await tester.pump();
      await app.submit();
      await app.waitFor(find.textContaining('Wrong password'));
      await tester.pump(const Duration(seconds: 1));
      await expectTextsReadable(tester, reason: 'deletion');

      await tester.enterText(find.byType(TextField), password);
      await tester.pump();
      await app.submit();
      await app.waitFor(find.text('Your Vektor account is deleted'));
      await tester.pump(const Duration(seconds: 1));
      await expectTextsReadable(tester, reason: 'sign-in');
    });
  }
}
