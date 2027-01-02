import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vektor_app/src/local/settings.dart';
import 'package:vektor_app/src/ui/accounts/account_form_screen.dart';
import 'package:vektor_app/src/ui/accounts/delete_account_screen.dart';
import 'package:vektor_app/src/ui/leave_form_screen.dart';
import 'package:vektor_app/src/ui/main_screen.dart';
import 'package:vektor_app/src/ui/plan/income_fields.dart';
import 'package:vektor_app/src/ui/settings/currency_screen.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../support/app_harness.dart';
import '../../support/broken_words.dart';
import '../../support/contrast.dart';
import '../../support/forecast.dart';
import '../import/statement_support.dart';

ExpectedIncome _income(num amount) => ExpectedIncome(
  usual: IncomeAmount(euros(amount)),
  cautious: IncomeAmount(euros(amount)),
);

/// The screens of the setup, the plan, the accounts and the settings on every
/// size.
void main() {
  Future<void> walk(
    WidgetTester tester,
    AppHarness app,
    Future<void> Function(String screen) check,
  ) async {
    Future<void> open(Finder finder) async {
      await app.tap(finder);
      await tester.pumpAndSettle();
    }

    void goTo(String step) {
      app.server.settings['setup_step'] = step;
      app.server.change();
    }

    final empty = {
      'primary_currency': null,
      'time_zone': null,
      'threshold_primary': null,
      'setup_step': 'language',
    };
    final server = app.server;
    server.settings.addAll(empty);
    await app.signIn();
    await check('basics');
    await open(find.byIcon(Icons.chevron_right_rounded).first);
    await check('currencies');
    await open(find.byIcon(Icons.chevron_left_rounded));

    server.settings.addAll({
      'primary_currency': 'EUR',
      'time_zone': 'America/Argentina/Buenos_Aires',
    });
    goTo('modules');
    await app.waitFor(find.byType(Switch));
    await check('modules');

    goTo('accounts');
    await app.waitFor(find.byType(TextButton));
    await check('no accounts');

    server
      ..addAccount('Повседневная карта с длинным названием', minor: -123456789)
      ..addAccount('Подушка', type: 'savings', minor: 99999999999999)
      ..change();
    await app.waitFor(find.textContaining('Подушка'));
    await check('accounts step');

    goTo('threshold');
    await app.waitFor(find.byType(TextField));
    await check('threshold step');

    server.settings['threshold_primary'] = 20000;
    goTo('income');
    await app.waitFor(find.byType(IncomeFields));
    await check('income step');
    await open(
      find
          .descendant(
            of: find.byType(IncomeFields),
            matching: find.byType(InkWell),
          )
          .at(1),
    );
    await check('income by rate');

    server.addPlanVersion(
      IncomeSchedule(day: 31, accountId: server.accounts.keys.first),
    );
    final income = server.addPlanVersion(_income(280000));
    server.addPlanVersion(_income(150000), from: '2027-03-01', itemId: income);
    goTo('done');
    await app.waitFor(find.byType(MainScreen));
    await open(find.byIcon(Icons.article_outlined));
    await app.waitFor(find.byIcon(Icons.chevron_right_rounded));
    await check('plan');
    for (final (index, name) in ['payout day', 'income'].indexed) {
      await open(find.byIcon(Icons.chevron_right_rounded).at(index));
      await check(name);
      await open(find.byIcon(Icons.chevron_left_rounded));
    }
    await open(find.byIcon(Icons.more_horiz_rounded));
    await open(find.byIcon(Icons.chevron_right_rounded).first);
    await app.waitFor(find.textContaining('Подушка'));
    await check('accounts');

    await open(find.byIcon(Icons.delete_outline_rounded).first);
    expect(find.byType(DeleteAccountScreen), findsOneWidget);
    await check('delete');
    await open(find.byIcon(Icons.chevron_left_rounded));
    await open(find.byType(FilledButton));
    expect(find.byType(AccountFormScreen), findsOneWidget);
    await check('new account');
    final form = tester.element(find.byType(AccountFormScreen));
    final data = (form.widget as AccountFormScreen).data;
    late Settings settings;
    await waitForData(app, data.settings, (next) {
      if (next != null) settings = next;

      return next != null;
    });
    for (final screen in [
      const LeaveFormScreen(
        warning: 'The account may have been added already',
        text: 'Check the list when there is a connection.',
      ),
      CurrencyScreen(data: data, settings: settings),
    ]) {
      unawaited(
        Navigator.of(form)
            .push(MaterialPageRoute<void>(builder: (_) => screen)),
      );
      await tester.pumpAndSettle();
      await check('$screen');
      await open(find.byIcon(Icons.chevron_left_rounded));
    }
    await open(find.byIcon(Icons.chevron_left_rounded));
    await open(find.byIcon(Icons.chevron_left_rounded));

    await open(find.byIcon(Icons.chevron_right_rounded).at(4));
    await app.waitUntil(
      () => find.byIcon(Icons.chevron_right_rounded).evaluate().length > 4,
      reason: 'the fifth row',
    );
    await tester.pump(const Duration(seconds: 1));
    await check('settings');

    for (final (index, name) in [
      'language',
      'theme',
      'time zone',
      'threshold',
    ].indexed) {
      await open(find.byIcon(Icons.chevron_right_rounded).at(index));
      await check(name);
      await open(find.byIcon(Icons.chevron_left_rounded));
    }
  }

  for (final (name, language, size, textScale) in [
    ('a small phone', 'ru', const Size(320, 568), 1.0),
    ('a large font', 'ru', const Size(390, 844), 2.0),
    ('a wide window', 'ru', const Size(1440, 900), 1.0),
    ('a low window', 'ru', const Size(900, 360), 1.3),
    ('a small phone, a large font', 'ru', const Size(320, 568), 2.0),
    ('a small phone, Ukrainian', 'uk', const Size(320, 568), 2.0),
    ('a small phone, English', 'en', const Size(320, 568), 2.0),
  ]) {
    testApp('the texts fit: $name', (tester, app) async {
      await app.show(
        locale: Locale(language),
        size: size,
        textScale: textScale,
      );

      // An overflow fails the test by itself.
      await walk(tester, app, (screen) async {
        // Ukrainian: with the real letters below, see [expectContrast].
        if (language != 'uk') {
          await expectLater(
            tester,
            meetsGuideline(textContrastGuideline),
            reason: screen,
          );
        }

        if (language != 'en') {
          expect(find.textContaining(RegExp('[А-я]')), findsWidgets);
        }
      });
    });
  }

  for (final language in ['ru', 'uk']) {
    testApp('no word is broken on a small phone with a large font, $language', (
      tester,
      app,
    ) async {
      await loadNunito(tester);
      await app.show(
        locale: Locale(language),
        size: const Size(320, 568),
        textScale: 2,
      );
      final broken = {for (final word in brokenWords(tester)) 'sign-in: $word'};

      await walk(tester, app, (screen) async {
        for (final word in brokenWords(tester)) {
          // The name of a currency may go on after its hyphen.
          if (screen != 'currencies' ||
              !word.contains(RegExp(r'\p{L}-\p{L}', unicode: true))) {
            broken.add('$screen: $word');
          }
        }
        await expectTextsReadable(tester, reason: screen);
      });

      expect(broken, isEmpty);
    });
  }

  testApp('no highlight has sharp corners', (tester, app) async {
    await app.show();

    await walk(tester, app, (screen) async {
      for (final element in find.byType(InkWell).evaluate()) {
        final InkWell(:borderRadius, :customBorder) = element.widget as InkWell;
        final material = find
            .ancestor(
              of: find.byElementPredicate((other) => other == element),
              matching: find.byType(Material),
            )
            .first;
        final Material(:clipBehavior, :shape, borderRadius: radius) = tester
            .widget<Material>(material);
        // A larger one cuts nothing off.
        final isCut =
            clipBehavior != Clip.none &&
            tester.getSize(material) == element.size;
        expect(
          borderRadius ?? customBorder ?? (isCut ? radius ?? shape : null),
          isNotNull,
          reason: '$screen ${element.widget}',
        );
      }
    });
  });

  testApp('every control has a name and a size to touch', (tester, app) async {
    final semantics = tester.ensureSemantics();
    await app.show();

    await walk(tester, app, (screen) async {
      await expectLater(
        tester,
        meetsGuideline(labeledTapTargetGuideline),
        reason: screen,
      );
      await expectLater(
        tester,
        meetsGuideline(iOSTapTargetGuideline),
        reason: screen,
      );
    });
    semantics.dispose();
  });
}
