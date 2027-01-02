import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' hide Chip;
import 'package:vektor_app/l10n/app_localizations.dart';
import 'package:vektor_app/src/ui/app_card.dart';
import 'package:vektor_app/src/ui/chip.dart';
import 'package:vektor_app/src/ui/entry.dart';
import 'package:vektor_app/src/ui/pairs/invite_screen.dart';
import 'package:vektor_app/src/ui/pairs/pairs_screen.dart';
import 'package:vektor_app/src/ui/screen_layout.dart';
import 'package:vektor_app/src/ui/settings/settings_screen.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../support/app_harness.dart';
import '../../support/broken_words.dart';
import '../debts/debts_support.dart';
import 'pairs_support.dart';

/// The currency of a ledger that does not exist yet: the main one is EUR, the
/// second one CZK (UC-22).
void main() {
  const note =
      'It is your second currency: this ledger will not be part of your '
      'everyday spending, the forecast or “can spend”.';

  Future<void> openForm(AppHarness app, {String login = 'sam'}) async {
    await app.tap(find.widgetWithText(MainButton, 'Invite'));
    await app.waitFor(find.byType(InviteScreen));
    await app.settle();
    await app.tester.enterText(app.field('Login of the other person'), login);
    await app.tester.pump();
  }

  /// That one chip is chosen.
  String chosen(WidgetTester tester) => tester
      .widgetList<Chip>(find.byType(Chip))
      .singleWhere((chip) => chip.isSelected)
      .label;

  bool canAccept(WidgetTester tester) => tester
      .widget<FilledButton>(find.widgetWithText(FilledButton, 'Accept'))
      .enabled;

  Finder inCard(String login, String text) => find.descendant(
    of: find.ancestor(of: find.text(login), matching: find.byType(AppCard)),
    matching: find.textContaining(text),
  );

  const currencyRefusal = ('invitationRejected', {'reason': 'currency'});

  /// The other one asks again, in another currency. This device gets it only with
  /// the next [FakeServer.change].
  void askIn(AppHarness app, String id, String currency) =>
      app.server.pairs[id] = {...app.server.pairs[id]!, 'currency': currency};

  testApp('AC-204: the main currency is chosen, the second one can be', (
    tester,
    app,
  ) async {
    app.server.turnOnSecond();
    await app.openPairs();
    await openForm(app);
    expect(find.text('Currency of the ledger'), findsOneWidget);
    expect(chosen(tester), 'EUR €');
    expect(find.text('It cannot be changed later.'), findsOneWidget);
    expect(find.textContaining(note), findsNothing);

    await app.tap(find.text('CZK Kč'));
    await tester.pump();
    expect(chosen(tester), 'CZK Kč');
    expect(find.text('It cannot be changed later.'), findsOneWidget);
    expect(find.text(note), findsOneWidget);
    await app.submit();
    await app.waitFor(find.text('The invitation is sent'));
    expect(app.lastPayload, {'login': 'sam', 'currency': 'CZK'});
  });

  for (final hasSecond in [false, true]) {
    testApp('AC-204: with one currency there is no choice, a second one that '
        'is off: $hasSecond', (tester, app) async {
      if (hasSecond) {
        app.server
          ..turnOnSecond()
          ..turnOffSecond();
      }
      await app.openPairs();
      await openForm(app);

      expect(find.text('The ledger will be in EUR'), findsOneWidget);
      expect(find.text('It cannot be changed later.'), findsOneWidget);
      expect(find.byType(Chip), findsNothing);
      await app.submit();
      await app.waitFor(find.text('The invitation is sent'));
      expect(app.lastPayload, {'login': 'sam', 'currency': 'EUR'});
    });
  }

  testApp('AC-104: a currency that the other one does not have is refused at '
      'the choice', (tester, app) async {
    const text =
        'This person does not have CZK in the app. '
        'Choose another currency, or ask them to add it.';
    app.server.turnOnSecond();
    await app.openPairs();
    await openForm(app);
    await app.tap(find.text('CZK Kč'));
    app.server.commandRefusal = (
      'invitationRejected',
      const {'reason': 'currency'},
    );
    await app.submit();
    await app.waitFor(find.text(text));
    expect(find.text('User not found'), findsNothing);
    expect(app.server.pairs, isEmpty);

    // It was about the other currency.
    app.server.commandRefusal = null;
    await app.tap(find.text('EUR €'));
    await tester.pump();
    expect(find.text(text), findsNothing);
    await app.submit();
    await app.waitFor(find.text('The invitation is sent'));
    expect(app.lastPayload, {'login': 'sam', 'currency': 'EUR'});
  });

  testApp('the module goes while the second currency is chosen: the form says '
      'what will be sent', (tester, app) async {
    app.server.turnOnSecond();
    await app.openPairs();
    await openForm(app);
    await app.tap(find.text('CZK Kč'));
    app.server.turnOffSecond();

    await app.waitFor(find.text('The ledger will be in EUR'));
    await app.submit();
    await app.waitFor(find.text('The invitation is sent'));
    expect(app.lastPayload, {'login': 'sam', 'currency': 'EUR'});
  });

  testApp('AC-204: the currency is seen before the answer, and is a part of '
      'it', (tester, app) async {
    app.server.turnOnSecond();
    app.server.addPair('kim', PairStatus.invited, isInviter: false);
    final sam = app.server.addPair(
      'sam',
      PairStatus.invited,
      isInviter: false,
      currency: 'CZK',
    );
    await app.openPairs();

    expect(inCard('kim', 'The ledger will be in EUR'), findsOneWidget);
    expect(inCard('kim', note), findsNothing);
    expect(inCard('sam', 'The ledger will be in CZK'), findsOneWidget);
    expect(inCard('sam', note), findsOneWidget);

    await app.tap(find.bySemanticsLabel('Accept: sam'));
    await app.waitFor(find.text('you are linked'));
    expect(app.lastPayload, {'pairId': sam, 'accept': true, 'currency': 'CZK'});
  });

  testApp('AC-204: with the second currency off the invitation can only be '
      'declined, the card leads to the settings', (tester, app) async {
    final sam = app.server.addPair(
      'sam',
      PairStatus.invited,
      isInviter: false,
      currency: 'CZK',
    );
    app.server
      ..turnOnSecond()
      ..turnOffSecond();
    await app.openPairs();
    expect(find.text('The ledger will be in CZK'), findsOneWidget);
    expect(canAccept(tester), isFalse);
    expect(
      find.text('To accept, turn on the module “Second currency”'),
      findsOneWidget,
    );

    await app.tap(find.text('Open the settings'));
    await app.waitFor(find.byType(SettingsScreen));
    await app.settle();
    await app.tap(find.text('Separate accounts and exchange'));
    await app.waitUntil(() => app.server.applied.isNotEmpty);
    await app.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    await app.waitUntil(() => canAccept(tester));
    expect(find.textContaining('To accept'), findsNothing);

    app.server.turnOffSecond();
    await app.waitUntil(() => !canAccept(tester));
    await app.tap(find.text('Decline'));
    await app.waitFor(find.text('No joint payers yet'));
    expect(app.lastPayload, {
      'pairId': sam,
      'accept': false,
      'currency': 'CZK',
    });
  });

  for (final button in ['Accept', 'Decline']) {
    testApp('AC-204: an invitation that has changed meanwhile is not answered '
        'with "$button"', (tester, app) async {
      app.server.turnOnSecond();
      final sam = app.server.addPair(
        'sam',
        PairStatus.invited,
        isInviter: false,
      );
      await app.openPairs();
      askIn(app, sam, 'CZK');
      await app.tap(find.text(button));
      await app.waitFor(
        find.text('The invitation has changed, look at it again'),
      );
      expect(app.server.applied, isEmpty);

      // The new one is there, and it is the one that is answered.
      app.server.change();
      await app.waitFor(find.text('The ledger will be in CZK'));
      expect(
        find.text('The invitation has changed, look at it again'),
        findsOneWidget,
      );
      await app.tap(find.text(button));
      await app.waitUntil(() => app.server.applied.isNotEmpty);
      expect(app.lastPayload, {
        'pairId': sam,
        'accept': button == 'Accept',
        'currency': 'CZK',
      });
      await app.settle();
      expect(find.textContaining('has changed'), findsNothing);
    });
  }

  testApp('AC-204: the link is there already, in another currency: that is '
      'said above it', (tester, app) async {
    app.server.turnOnSecond();
    final sam = app.server.addPair('sam', PairStatus.invited, isInviter: false);
    await app.openPairs();
    askIn(app, sam, 'CZK');
    await app.tap(find.text('Accept'));
    await app.waitFor(find.textContaining('The invitation has changed'));

    app.server.setPairStatus(sam, PairStatus.active);
    await app.waitFor(find.text('you are linked'));
    final changed = find.text('The invitation has changed, look at it again');
    expect(
      tester.getTopLeft(changed).dy,
      lessThan(tester.getTopLeft(find.text('you are linked')).dy),
    );
  });

  testApp('a refusal about one currency goes when the invitation is in another '
      'one', (tester, app) async {
    app.server.turnOnSecond();
    final sam = app.server.addPair('sam', PairStatus.invited, isInviter: false);
    await app.openPairs();
    app.server.commandRefusal = (
      'invitationRejected',
      const {'reason': 'inviterCurrency'},
    );
    await app.tap(find.text('Accept'));
    final refusal = find.text(
      'sam cannot keep the ledger in this currency any more. '
      'You can decline the invitation.',
    );
    await app.waitFor(refusal);
    // There is nothing that this user could add.
    expect(find.textContaining('Add it as the second'), findsNothing);

    askIn(app, sam, 'CZK');
    app.server.change();
    await app.waitFor(find.text('The ledger will be in CZK'));
    expect(refusal, findsNothing);
  });

  testApp('AC-204: "Invite again" asks in the currency that was declined', (
    tester,
    app,
  ) async {
    app.server
      ..turnOnSecond()
      ..addPair('max', PairStatus.declined, currency: 'CZK');
    await app.openPairs();
    await app.tap(find.text('Invite again'));
    await app.waitFor(find.text('The invitation is sent'));
    expect(app.lastPayload, {'login': 'max', 'currency': 'CZK'});
  });

  testApp('an invitation that was sent says its currency to a user with two', (
    tester,
    app,
  ) async {
    app.server
      ..turnOnSecond()
      ..addPair('kim', PairStatus.invited, currency: 'CZK')
      ..addPair('max', PairStatus.declined);
    await app.openPairs();
    expect(inCard('kim', 'The ledger will be in CZK'), findsOneWidget);
    expect(inCard('max', 'The ledger will be in EUR'), findsOneWidget);

    // Only the other currency is worth a word then.
    app.server.turnOffSecond();
    await app.waitUntil(
      () => inCard('max', 'The ledger will be').evaluate().isEmpty,
    );
    expect(inCard('kim', 'The ledger will be in CZK'), findsOneWidget);
  });

  testApp('"Invite again" is refused for the currency: the card says where '
      'another one is chosen', (tester, app) async {
    app.server
      ..turnOnSecond()
      ..addPair('max', PairStatus.declined, currency: 'CZK')
      ..commandRefusal = currencyRefusal;
    await app.openPairs();
    await app.tap(find.text('Invite again'));
    await app.waitFor(
      find.text(
        'This person does not have CZK in the app. Ask them to add it.',
      ),
    );
    expect(
      find.text('To invite in another currency, press “Invite” below.'),
      findsOneWidget,
    );
    // There is nothing that this user could add.
    expect(find.text('Open the settings'), findsNothing);
  });

  testApp('a declined invitation in a currency that the user does not have any '
      'more cannot be sent again', (tester, app) async {
    app.server
      ..turnOnSecond()
      ..addPair('max', PairStatus.declined, currency: 'PLN')
      ..addPair('kim', PairStatus.declined, currency: 'CZK');
    await app.openPairs();
    expect(
      inCard(
        'max',
        'You do not have PLN in the app any more. '
            'To invite in another currency, press “Invite” below.',
      ),
      findsOneWidget,
    );
    expect(inCard('max', 'Invite again'), findsNothing);
    expect(inCard('kim', 'any more'), findsNothing);
    expect(inCard('kim', 'Invite again'), findsOneWidget);
  });

  for (final second in [null, 'PLN']) {
    testApp('AC-104: without the currency of the ledger the refusal leads to '
        'the settings, the second one: $second', (tester, app) async {
      if (second != null) app.server.turnOnSecond(currency: second);
      app.server
        ..addPair('sam', PairStatus.invited, isInviter: false, currency: 'CZK')
        ..commandRefusal = currencyRefusal;
      await app.openPairs();
      await app.tap(find.text('Accept'));
      await app.waitFor(find.textContaining('You do not have CZK'));
      expect(
        find.text(
          'Add it as the second currency in the settings, '
          'or decline the invitation.',
        ),
        findsOneWidget,
      );

      await app.tap(find.text('Open the settings'));
      await app.waitFor(find.byType(SettingsScreen));
      await app.settle();

      // What was said before is not true any more.
      app.server
        ..commandRefusal = null
        ..turnOnSecond()
        ..change();
      await app.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      await app.waitFor(find.textContaining(note));
      expect(find.textContaining('You do not have CZK'), findsNothing);
      await app.tap(find.text('Accept'));
      await app.waitFor(find.text('you are linked'));
    });
  }

  for (final holder in ['account', 'ledger']) {
    testApp('AC-104: the second currency is another one and cannot be changed '
        'because of its $holder: the refusal does not ask for it', (
      tester,
      app,
    ) async {
      app.server
        ..turnOnSecond(currency: 'PLN')
        ..addPair('sam', PairStatus.invited, isInviter: false, currency: 'CZK')
        ..commandRefusal = currencyRefusal;
      if (holder == 'account') {
        app.server.addAccount('Zloty', isSecond: true);
      } else {
        app.server.addPair('kim', PairStatus.active, currency: 'PLN');
      }
      await app.openPairs();
      await app.tap(find.text('Accept'));
      await app.waitFor(find.textContaining('You do not have CZK'));
      expect(
        find.text(
          'Your second currency is PLN, and it cannot be changed: an account '
          'or a shared ledger is in it. You can decline the invitation.',
        ),
        findsOneWidget,
      );
      expect(find.textContaining('Add it as the second'), findsNothing);
      expect(find.text('Open the settings'), findsNothing);
    });
  }

  testApp('AC-206: each link has its own currency, and one that is off has no '
      'amount', (tester, app) async {
    final server = app.server..turnOnSecond();
    for (final (login, status, currency) in [
      ('kim', PairStatus.active, 'EUR'),
      ('old', PairStatus.broken, 'PLN'),
      ('sam', PairStatus.active, 'CZK'),
    ]) {
      server.addShared(
        server.addPair(login, status, currency: currency),
        14000,
      );
    }
    await app.openPairs();

    List<(String, String?, String?)> lines() => [
      for (final entry in tester.widgetList<Entry>(find.byType(Entry)))
        (entry.title, entry.text, entry.value?.replaceAll('\u00A0', ' ')),
    ];
    expect(lines(), [
      ('kim', 'owes you', '70.00 EUR'),
      ('sam', 'owes you', '70.00 CZK'),
      ('old', 'owes you, the link is broken', '70.00 PLN'),
    ]);

    server.turnOffSecond();
    await app.waitFor(find.textContaining('turn the module on to see it'));
    expect(lines(), [
      ('kim', 'owes you', '70.00'),
      (
        'sam',
        'This ledger is in your second currency: turn the module on to see it',
        null,
      ),
      ('old', 'owes you, the link is broken', '70.00 PLN'),
    ]);
  });

  for (final language in ['en', 'ru', 'uk']) {
    testApp('the currency of a ledger in $language with a large font on a '
        'narrow phone', (tester, app) async {
      final locale = Locale(language);
      final texts = lookupAppLocalizations(locale);
      final server = app.server..turnOnSecond();
      await loadNunito(tester);

      Future<void> check(String state) async {
        await app.settle();
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: state);
        expect(brokenWords(tester), isEmpty, reason: state);
      }

      await app.openPairs(
        locale: locale,
        size: const Size(320, 640),
        textScale: 2,
      );
      await app.tap(find.widgetWithText(MainButton, texts.pairsInvite));
      await app.waitFor(find.byType(InviteScreen));
      await app.tap(find.text('CZK Kč'));
      await check('second');
      await tester.enterText(find.byType(TextField), 'sam');
      await tester.pump();
      server.commandRefusal = (
        'invitationRejected',
        const {'reason': 'currency'},
      );
      await app.submit();
      await app.waitFor(find.text(texts.pairsOtherCurrencyChoice('CZK')));
      await check('refused');
      server.commandRefusal = null;
      await app.tap(find.byTooltip(texts.back));
      await tester.pumpAndSettle();

      server
        ..addPair('sam', PairStatus.invited, isInviter: false, currency: 'CZK')
        ..addPair('kim', PairStatus.active, currency: 'CZK')
        ..change();
      await app.waitFor(find.text(texts.pairsAccept));
      await check('received');
      server.turnOffSecond();
      await app.waitFor(find.text(texts.pairsAcceptOff));
      expect(find.byType(PairsScreen), findsOneWidget);
      await check('received, off');

      server
        ..pairs.clear()
        ..addPair('max', PairStatus.declined, currency: 'CZK')
        ..addPair('old', PairStatus.declined, currency: 'PLN')
        ..turnOnSecond()
        ..change();
      await app.waitFor(find.textContaining(texts.pairsAgainGone('PLN')));
      await check('declined');
      server.commandRefusal = currencyRefusal;
      await app.tap(find.text(texts.pairsInviteAgain));
      await app.waitFor(find.text(texts.pairsInviteOther));
      await check('declined, refused');

      server
        ..pairs.clear()
        ..addPair('sam', PairStatus.invited, isInviter: false, currency: 'PLN')
        ..change();
      await app.waitFor(find.text(texts.pairsAccept));
      await app.tap(find.text(texts.pairsAccept));
      await app.waitFor(find.text(texts.pairsOtherCurrencyText));
      await check('received, refused');
      server
        ..addAccount('Crowns', isSecond: true)
        ..change();
      await app.waitFor(find.text(texts.pairsSecondFixed('CZK')));
      await check('received, refused for good');
    });
  }
}
