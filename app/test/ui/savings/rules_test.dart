import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' hide Chip, Split;
import 'package:vektor_app/l10n/app_localizations.dart';
import 'package:vektor_app/src/ui/chip.dart';
import 'package:vektor_app/src/ui/savings/rule_form_screen.dart';
import 'package:vektor_app/src/ui/savings/rule_text.dart';
import 'package:vektor_app/src/ui/savings/rules_screen.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../support/app_harness.dart';
import '../../support/broken_words.dart';
import '../../support/columns.dart';
import '../../support/forecast.dart';
import '../../support/savings.dart';
import '../plan/plan_support.dart' show choose, payloadOf, type;
import 'savings_support.dart';

void main() {
  SavingsIds add(AppHarness app) {
    final ids = addSavings(app);
    app.server.editFeed = (feed) =>
        withSavings(withForecast(feed), viewsOf(ids));

    return ids;
  }

  Future<void> openRules(
    AppHarness app, {
    Locale locale = const Locale('en'),
    Size size = const Size(390, 844),
    double textScale = 1,
    Brightness brightness = Brightness.light,
  }) async {
    await openSavings(
      app,
      locale: locale,
      size: size,
      textScale: textScale,
      brightness: brightness,
    );
    await app.tap(find.text(lookupAppLocalizations(locale).rules));
    await app.waitFor(find.byType(RulesScreen));
    await app.tester.pumpAndSettle();
  }

  Finder rule(String amount, String name) => find.byWidgetPredicate(
    (widget) =>
        widget is RuleText && widget.amount == amount && widget.name == name,
  );

  Finder chip(String label) => find.widgetWithText(Chip, label);

  bool isChosen(AppHarness app, String label) =>
      app.tester.widget<Chip>(chip(label)).isSelected;

  testApp('S-7g a first rule is added', (tester, app) async {
    final ids = add(app);
    await openRules(app);
    await app.waitFor(find.text('No rules yet'));

    await app.tap(find.text('Add a rule'));
    await app.waitFor(find.text('New rule'));
    await app.waitFor(find.text('Enter the amount.'));
    expect(find.text('Any account'), findsOneWidget);
    expect(
      find.text(
        'The rule works only for new transactions. What is recorded already '
        'does not change.',
      ),
      findsOneWidget,
    );
    await type(app, {'Exact amount': '100'});
    expect(find.text('Choose what to set it aside for.'), findsOneWidget);
    expect(app.canSubmit, isFalse);
    await app.tap(chip('Laptop'));
    await app.submit();
    await app.waitFor(find.text('The rule is saved'));

    expect(payloadOf(app), {
      'toAccountId': ids.pillow,
      'amount': euros(100).toJson(),
      'target': SavingsTarget.goal(ids.laptop).toJson(),
    });
    expect(rule('100.00', 'Laptop'), findsOneWidget);
    expect(find.text('From any account to Pillow'), findsOneWidget);
    await app.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.text('1 rule'), findsOneWidget);
  });

  testApp('a rule can name the account that the money leaves', (
    tester,
    app,
  ) async {
    final ids = add(app);
    await openRules(app);
    await app.tap(find.text('Add a rule'));
    await app.waitFor(find.text('New rule'));
    await type(app, {'Exact amount': '100'});
    await app.tap(chip('Emergency cushion'));
    expect(
      find.text(
        'It works when the money is seen on Pillow. Choose an account only if '
        'Pillow sends no notifications.',
      ),
      findsOneWidget,
    );
    expect(find.textContaining('even a purchase'), findsNothing);
    await choose(app, 'From account, if you like', 'Card');
    expect(
      find.text(
        'Every expense of exactly this amount from Card will be set aside, '
        'even a purchase',
      ),
      findsOneWidget,
    );
    expect(
      find.text(
        'It works as soon as the money leaves Card. Choose it only if Pillow '
        'sends no notifications.',
      ),
      findsOneWidget,
    );
    await app.submit();
    await app.waitFor(find.text('The rule is saved'));

    expect(payloadOf(app)['fromAccountId'], ids.card);
    expect(find.text('From Card to Pillow'), findsOneWidget);
  });

  testApp('the section says that a rule does nothing', (tester, app) async {
    final ids = add(app);
    app.server
      ..addRule(ids.pillow, 10000, SavingsTarget.cushion)
      ..addRule(ids.pillow, 5000, SavingsTarget.goal(ids.card));
    await openSavings(app);

    expect(find.text('2 rules, 1 does nothing'), findsOneWidget);
  });

  testApp('a rule is changed, only the changed one can be saved', (
    tester,
    app,
  ) async {
    final ids = add(app);
    final id = app.server.addRule(
      ids.pillow,
      10000,
      SavingsTarget.cushion,
      fromId: ids.card,
    );
    await openRules(app);
    await app.tap(rule('100.00', 'Emergency cushion'));
    await app.waitFor(find.byType(RuleFormScreen));
    await app.waitFor(find.text('Nothing has changed yet.'));
    expect(isChosen(app, 'Emergency cushion'), isTrue);

    await app.tap(chip('Laptop'));
    await choose(app, 'From account, if you like', 'Any account');
    await app.submit();
    await app.waitFor(rule('100.00', 'Laptop'));

    expect(payloadOf(app), {
      'ruleId': id,
      'toAccountId': ids.pillow,
      'amount': euros(100).toJson(),
      'target': SavingsTarget.goal(ids.laptop).toJson(),
    });
  });

  testApp('two rules cannot fit the same transfer, two similar ones say which '
      'works', (tester, app) async {
    final ids = add(app);
    app.server.addRule(ids.pillow, 10000, SavingsTarget.cushion);
    await openRules(app);
    await app.tap(find.text('Add a rule'));
    await app.waitFor(find.text('New rule'));
    await type(app, {'Exact amount': '100'});
    await app.tap(chip('Laptop'));

    expect(
      find.text(
        'There is a rule with this amount and these accounts already, for '
        'Emergency cushion.',
      ),
      findsOneWidget,
    );
    expect(app.canSubmit, isFalse);

    await choose(app, 'From account, if you like', 'Card');

    expect(find.text('There is a similar rule'), findsOneWidget);
    await expectTogether(
      tester,
      'There is a similar rule',
      'From account, if you like',
    );
    expect(
      find.text(
        'From any account to Pillow, for Emergency cushion. When both fit, the '
        'rule that names the account the money leaves works.',
      ),
      findsOneWidget,
    );
    expect(app.canSubmit, isTrue);
  });

  testApp('a lost answer adds one rule', (tester, app) async {
    add(app);
    await openRules(app);
    await app.tap(find.text('Add a rule'));
    await app.waitFor(find.text('New rule'));
    await type(app, {'Exact amount': '100'});
    await app.tap(chip('Laptop'));
    app.server.losesAnswerTo = 'POST /v1/commands';
    await app.submit();
    await app.waitFor(find.text('Try again'));

    await app.tap(find.byTooltip('Back'));
    await app.waitFor(find.text('The rule may have been added already'));
    await app.tap(find.text('Stay'));
    await tester.pumpAndSettle();
    await app.submit();
    await app.waitFor(find.text('The rule is saved'));

    expect(app.server.transferRules, hasLength(1));
    expect(app.server.applied, hasLength(1));
  });

  testApp('a rule is deleted after the question', (tester, app) async {
    final ids = add(app);
    final id = app.server.addRule(ids.pillow, 10000, SavingsTarget.cushion);
    await openRules(app);
    await app.tap(rule('100.00', 'Emergency cushion'));
    await app.waitFor(find.byType(RuleFormScreen));
    await app.tap(find.text('Delete the rule'));
    await app.waitFor(find.text('Delete the rule?'));
    expect(
      find.text(
        'What it has set aside stays. New transfers will not be set aside by '
        'it.',
      ),
      findsOneWidget,
    );
    await app.submit();
    await app.waitFor(find.text('The rule is deleted'));
    await tester.pumpAndSettle();

    expect(payloadOf(app), {'ruleId': id});
    expect(find.byType(RuleFormScreen), findsNothing);
    expect(find.text('No rules yet'), findsOneWidget);
  });

  testApp('a rule that another device has deleted cannot be saved, but its '
      'deletion is done', (tester, app) async {
    final ids = add(app);
    app.server.addRule(ids.pillow, 10000, SavingsTarget.cushion);
    await openRules(app);
    await app.tap(rule('100.00', 'Emergency cushion'));
    await app.waitFor(find.byType(RuleFormScreen));
    app.server.commandRefusal = ('notFound', const {});
    await type(app, {'Exact amount': '120'});
    await app.submit();
    await app.waitFor(find.text('The rule cannot be saved'));

    await app.tap(find.text('Delete the rule'));
    await app.waitFor(find.text('Delete the rule?'));
    await app.submit();
    await app.waitFor(find.text('The rule is deleted'));
  });

  for (final (name, reason, edit) in [
    (
      'whose goal is gone',
      'What it sets aside for was deleted or is on another account now.',
      (AppHarness app, SavingsIds ids) => app.server.addRule(
        ids.pillow,
        10000,
        const SavingsTarget.goal('00000000-0000-4000-a000-000000000099'),
      ),
    ),
    (
      'whose goal has moved',
      'What it sets aside for was deleted or is on another account now.',
      (AppHarness app, SavingsIds ids) => app.server.addRule(
        app.server.addAccount('Vault', type: 'savings'),
        10000,
        SavingsTarget.cushion,
      ),
    ),
    (
      'of an archived account',
      'Its account was deleted or is in the archive.',
      (AppHarness app, SavingsIds ids) {
        app.server.accounts[ids.card]!['status'] = 'archived';

        return app.server.addRule(
          ids.pillow,
          10000,
          SavingsTarget.cushion,
          fromId: ids.card,
        );
      },
    ),
  ]) {
    testApp('a rule $name says so and can be deleted', (tester, app) async {
      final id = edit(app, add(app));
      await openRules(app);

      await app.waitFor(find.text('This rule does nothing'));
      expect(find.textContaining(reason), findsOneWidget);
      expect(find.byType(RuleText), findsNothing);
      await app.tap(find.text('Delete the rule'));
      await app.waitFor(find.text('Delete the rule?'));
      await app.submit();
      await app.waitFor(find.text('No rules yet'));

      expect(payloadOf(app), {'ruleId': id});
    });
  }

  testApp('a rule of an archived account names another one to work again', (
    tester,
    app,
  ) async {
    final ids = add(app);
    app.server.accounts[ids.card]!['status'] = 'archived';
    app.server.addRule(
      ids.pillow,
      10000,
      SavingsTarget.cushion,
      fromId: ids.card,
    );
    await openRules(app);
    await app.tap(find.text('Change'));
    await app.waitFor(find.byType(RuleFormScreen));
    await app.waitFor(find.text('This account was deleted or archived.'));

    expect(
      find.text('This account was deleted or archived.'),
      findsNWidgets(2),
    );
    expect(app.canSubmit, isFalse);
    await choose(app, 'From account, if you like', 'Any account');
    await app.submit();
    await app.waitFor(rule('100.00', 'Emergency cushion'));
  });

  testApp('a rule that does nothing gets no other goal or account by itself', (
    tester,
    app,
  ) async {
    final ids = add(app);
    final vault = app.server.addAccount('Vault', type: 'savings');
    app.server
      ..accounts[vault]!['status'] = 'archived'
      ..addRule(vault, 10000, SavingsTarget.cushion)
      ..addRule(
        ids.pillow,
        20000,
        const SavingsTarget.goal('00000000-0000-4000-a000-000000000099'),
      )
      // One is left.
      ..editFeed = (feed) =>
          withSavings(withForecast(feed), [viewsOf(ids).first]);
    await openRules(app);
    await app.waitUntil(() => find.text('Change').evaluate().length == 2);

    await app.tap(find.text('Change').last);
    await app.waitFor(find.byType(RuleFormScreen));
    await app.waitFor(chip('Emergency cushion'));
    expect(isChosen(app, 'Emergency cushion'), isFalse);
    expect(find.text('Choose what to set it aside for.'), findsOneWidget);
    expect(app.canSubmit, isFalse);
    await app.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();

    await app.tap(find.text('Change').first);
    await app.waitFor(find.byType(RuleFormScreen));
    await tester.pumpAndSettle();
    await app.waitFor(find.text('This account was deleted or archived.'));
    expect(find.text('Pillow'), findsNothing);
    expect(
      find.text('This account was deleted or archived.'),
      findsNWidgets(2),
    );
    expect(app.canSubmit, isFalse);
    await choose(app, 'To account', 'Pillow');
    expect(isChosen(app, 'Emergency cushion'), isTrue);
    await app.submit();
    await app.waitFor(find.text('The rule is saved'));
    expect(payloadOf(app)['toAccountId'], ids.pillow);
  });

  testApp('without a connection the rules are only read', (tester, app) async {
    final ids = add(app);
    app.server.addRule(ids.pillow, 10000, SavingsTarget.cushion);
    await openSavings(app);
    await app.goOffline();
    await app.waitFor(find.textContaining('Data as of'));
    await app.tap(find.text('Transfer rules'));
    await app.waitFor(rule('100.00', 'Emergency cushion'));
    await tester.pumpAndSettle();

    expect(app.canSubmit, isFalse);
    expect(
      find.text('Savings can be changed only with a connection.'),
      findsOneWidget,
    );
    await tester.tap(rule('100.00', 'Emergency cushion'), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(find.byType(RuleFormScreen), findsNothing);
  });

  for (final (locale, brightness) in [
    (const Locale('en'), Brightness.light),
    (const Locale('ru'), Brightness.dark),
    (const Locale('uk'), Brightness.dark),
  ]) {
    testApp('the rules fit a small phone with large letters: $locale', (
      tester,
      app,
    ) async {
      await loadNunito(tester);
      final ids = add(app);
      app.server
        ..addRule(ids.pillow, 10000, SavingsTarget.goal(ids.trip))
        ..addRule(ids.pillow, 12345, SavingsTarget.cushion, fromId: ids.card)
        ..addRule(
          '00000000-0000-4000-9000-000000000099',
          500,
          SavingsTarget.cushion,
        );
      await openRules(
        app,
        locale: locale,
        size: const Size(320, 480),
        textScale: 2,
        brightness: brightness,
      );
      await app.waitFor(find.byType(RuleText));
      expect(tester.takeException(), isNull);
      expect(brokenWords(tester), isEmpty);
      await expectLater(tester, meetsGuideline(textContrastGuideline));

      await app.tap(find.byType(RuleText).first);
      await app.waitFor(find.byType(RuleFormScreen));
      await app.waitFor(find.byType(Chip));
      expect(tester.takeException(), isNull);
      expect(brokenWords(tester), isEmpty);
    });
  }
}
