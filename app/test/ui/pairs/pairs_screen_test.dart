import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vektor_app/src/ui/main_screen.dart';
import 'package:vektor_app/src/ui/app_card.dart';
import 'package:vektor_app/src/ui/chip_field.dart';
import 'package:vektor_app/src/ui/entry.dart';
import 'package:vektor_app/src/ui/module_switch.dart';
import 'package:vektor_app/src/ui/pairs/invite_screen.dart';
import 'package:vektor_app/src/ui/pairs/pairs_screen.dart';
import 'package:vektor_app/src/ui/screen_layout.dart';
import 'package:vektor_app/src/ui/settings/settings_screen.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../support/app_harness.dart';
import '../../support/broken_words.dart';
import '../debts/debts_support.dart';
import 'pairs_support.dart';

void main() {
  Future<void> openForm(AppHarness app) async {
    await app.tap(find.widgetWithText(MainButton, 'Invite'));
    await app.waitFor(find.byType(InviteScreen));
    await app.settle();
  }

  testApp('S-23: an invitation is sent and waits in the list', (
    tester,
    app,
  ) async {
    await app.openPairs();
    expect(find.text('No joint payers yet'), findsOneWidget);

    await openForm(app);
    expect(
      find.textContaining(
        'Capital and small letters in the login are different',
      ),
      findsOneWidget,
    );
    expect(app.canSubmit, isFalse);
    expect(find.text('Enter the login.'), findsOneWidget);
    await tester.enterText(app.field('Login of the other person'), ' sam ');
    await tester.pump();
    await app.submit();
    await app.waitFor(find.byType(PairsScreen));

    expect(app.server.applied.single['type'], 'invitePartner');
    expect(app.lastPayload, {'login': 'sam', 'currency': 'EUR'});
    expect(find.text('The invitation is sent'), findsOneWidget);
    await app.waitFor(find.text('sam'));
    expect(find.text('waiting for an answer, sent on Dec 24'), findsOneWidget);
    expect(find.text('declined'), findsNothing);
    expect(find.text('Invite again'), findsNothing);
    expect(find.text('No joint payers yet'), findsNothing);
  });

  for (final (id, code, params, text) in [
    ('S-23a', 'userNotFound', const <String, Object?>{}, 'User not found'),
    (
      'S-23b',
      'invitationRejected',
      const {'reason': 'self'},
      'This is your own login',
    ),
    (
      'S-23b',
      'invitationRejected',
      const {'reason': 'linked'},
      'You already keep shared expenses with sam',
    ),
    (
      'S-23b',
      'invitationRejected',
      const {'reason': 'received'},
      'sam has already invited you: go back and answer the invitation',
    ),
    (
      'S-23b',
      'invitationRejected',
      const {'reason': 'currency'},
      'This person does not have EUR in the app. Ask them to add it.',
    ),
  ]) {
    testApp('$id: the field says "$text"', (tester, app) async {
      await app.openPairs();
      await openForm(app);
      app.server.commandRefusal = (code, params);
      await tester.enterText(app.field('Login of the other person'), 'sam');
      await tester.pump();
      await app.submit();

      await app.waitFor(find.text(text));
      expect(
        find.descendant(
          of: find.ancestor(
            of: find.text('Login of the other person'),
            matching: find.byType(MergeSemantics),
          ),
          matching: find.text(text),
        ),
        params['reason'] == 'currency' ? findsNothing : findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.ancestor(
            of: find.text('Currency of the ledger'),
            matching: find.byType(ChipField),
          ),
          matching: find.text(text),
        ),
        params['reason'] == 'currency' ? findsOneWidget : findsNothing,
      );
      expect(find.byType(InviteScreen), findsOneWidget);

      // It was about the other login.
      await tester.enterText(app.field('Login of the other person'), 'kim');
      await tester.pump();
      expect(find.text(text), findsNothing);
    });
  }

  testApp('a refusal of a newer server is said above the form', (
    tester,
    app,
  ) async {
    await app.openPairs();
    await openForm(app);
    app.server.commandRefusal = ('invitationRejected', const {'reason': 'x'});
    await tester.enterText(app.field('Login of the other person'), 'sam');
    await tester.pump();
    await app.submit();

    await app.waitFor(find.text('The server has refused the request'));
    expect(find.text('User not found'), findsNothing);
  });

  testApp('after a lost answer the same invitation is sent again', (
    tester,
    app,
  ) async {
    await app.openPairs();
    await openForm(app);
    app.server.losesAnswerTo = 'POST /v1/commands';
    await tester.enterText(app.field('Login of the other person'), 'sam');
    await tester.pump();
    await app.submit();
    await app.waitFor(find.text('Server unavailable'));
    await app.submit();
    await app.waitFor(find.text('waiting for an answer, sent on Dec 24'));

    expect(find.byType(InviteScreen), findsNothing);
    expect(app.server.applied, hasLength(1));
    expect(app.server.pairs, hasLength(1));
  });

  for (final accept in [true, false]) {
    testApp('S-23: an invitation is ${accept ? 'accepted' : 'declined'}', (
      tester,
      app,
    ) async {
      final id = app.server.addPair(
        'sam',
        PairStatus.invited,
        isInviter: false,
      );
      await app.openPairs();
      expect(
        find.bySemanticsLabel('sam\ninvites you to keep shared expenses'),
        findsOneWidget,
      );
      expect(
        find.text(
          'The other person will see only the shared ledger, nothing else.',
        ),
        findsOneWidget,
      );

      await app.tap(find.text(accept ? 'Accept' : 'Decline'));
      await app.waitUntil(() => find.text('Accept').evaluate().isEmpty);
      await app.settle();

      expect(app.server.applied.single['type'], 'answerInvitation');
      expect(app.lastPayload, {
        'pairId': id,
        'accept': accept,
        'currency': 'EUR',
      });
      expect(
        find.text(
          accept
              ? 'You keep shared expenses with sam now'
              : 'The invitation is declined. '
                    'If you change your mind, invite this person yourself.',
        ),
        findsOneWidget,
      );
      expect(find.text('you are linked'), accept ? findsOne : findsNothing);
      expect(
        find.text('No joint payers yet'),
        accept ? findsNothing : findsOne,
      );
    });
  }

  testApp('of two invitations the chosen one is answered', (tester, app) async {
    app.server.addPair('kim', PairStatus.invited, isInviter: false);
    final sam = app.server.addPair('sam', PairStatus.invited, isInviter: false);
    await app.openPairs();

    await app.tap(find.bySemanticsLabel('Accept: sam'));
    await app.waitFor(find.text('you are linked'));

    expect(app.lastPayload, {'pairId': sam, 'accept': true, 'currency': 'EUR'});
    expect(find.text('kim'), findsOneWidget);
    expect(find.text('Accept'), findsOneWidget);
  });

  testApp('S-23b: the currencies are compared again at the answer', (
    tester,
    app,
  ) async {
    app.server.addPair('sam', PairStatus.invited, isInviter: false);
    await app.openPairs();
    app.server.commandRefusal = (
      'invitationRejected',
      const {'reason': 'currency'},
    );
    await app.tap(find.text('Accept'));

    await app.waitFor(
      find.text('You do not have EUR, the currency of this ledger with sam'),
    );
    expect(
      find.text(
        'Add it as the second currency in the settings, or decline the '
        'invitation.',
      ),
      findsOneWidget,
    );
    expect(find.text('Accept'), findsOneWidget);
  });

  for (final (button, code, reason, text) in [
    (
      'Accept: sam',
      'invitationRejected',
      'currency',
      'You do not have EUR, the currency of this ledger with sam',
    ),
    ('Decline: sam', 'busy', null, 'The server has refused the request'),
    (
      'Invite again: max',
      'invitationRejected',
      'received',
      'max has already invited you: answer the invitation in this list',
    ),
    ('Invite again: max', 'busy', null, 'The server has refused the request'),
  ]) {
    testApp('a refusal of "$button" ($code) is seen in its card, also on a '
        'small phone with a large font', (tester, app) async {
      app.server
        ..addPair('kim', PairStatus.invited, isInviter: false)
        ..addPair('sam', PairStatus.invited, isInviter: false)
        ..addPair('max', PairStatus.declined)
        ..addPair('noa', PairStatus.declined);
      await loadNunito(tester);
      await app.openPairs(size: const Size(320, 568), textScale: 2);
      app.server.commandRefusal = (code, {'reason': ?reason});

      // At the lower edge of the screen: what comes above it moves it out.
      await Scrollable.ensureVisible(
        tester.element(find.bySemanticsLabel(button)),
        alignment: 1,
      );
      await tester.pump();
      await app.act(() => tester.tap(find.bySemanticsLabel(button)));
      await app.waitFor(find.text(text));
      await app.settle();
      await tester.pumpAndSettle();

      final card = find.ancestor(
        of: find.text(text),
        matching: find.byType(AppCard),
      );
      expect(
        find.descendant(of: card, matching: find.bySemanticsLabel(button)),
        findsOneWidget,
      );
      final Rect(:top, :bottom) = tester.getRect(find.text(text));
      expect(top, greaterThanOrEqualTo(0));
      expect(bottom, lessThanOrEqualTo(568));
    });
  }

  testApp('a refusal about somebody who is gone is said above the cards', (
    tester,
    app,
  ) async {
    final id = app.server.addPair('max', PairStatus.declined);
    await app.openPairs();
    app.server.commandRefusal = ('userNotFound', const {});
    await app.tap(find.text('Invite again'));
    await app.waitFor(find.text('User not found'));

    app.server.deletePair(id);
    await app.waitUntil(() => find.text('max').evaluate().isEmpty);
    expect(find.text('User not found'), findsOneWidget);
  });

  testApp('AC-173: an invitation comes first, to invite is the second button', (
    tester,
    app,
  ) async {
    final sam = app.server.addPair('sam', PairStatus.invited, isInviter: false);
    await app.openPairs();
    expect(find.text('No joint payers yet'), findsNothing);
    expect(find.byType(MainButton), findsNothing);

    await app.tap(find.widgetWithText(SecondaryButton, 'Invite'));
    await app.waitFor(find.byType(InviteScreen));
    await app.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();

    app.server.setPairStatus(sam, PairStatus.declined);
    await app.waitFor(find.text('No joint payers yet'));
    expect(find.widgetWithText(MainButton, 'Invite'), findsOneWidget);
  });

  testApp('the links come before the broken ones and those of the deleted', (
    tester,
    app,
  ) async {
    app.server
      ..addPair(null, PairStatus.broken)
      ..addPair('ash', PairStatus.broken)
      ..addPair('sam', PairStatus.active)
      ..addPair('Kim', PairStatus.active);
    await app.openPairs();

    expect(
      [
        for (final entry in tester.widgetList<Entry>(find.byType(Entry)))
          entry.title,
      ],
      ['Kim', 'sam', 'ash', 'Deleted account'],
    );
  });

  testApp('a long login is not smaller than the other words and goes on in the '
      'next line after a dot or an @', (tester, app) async {
    const login = 'bartholomew.longlogin@example';
    app.server.addPair(login, PairStatus.invited, isInviter: false);
    await loadNunito(tester);
    await app.openMore(
      locale: const Locale('ru'),
      size: const Size(320, 568),
      textScale: 2,
    );

    /// The lines of the login where it stands with [style].
    Future<List<String>> linesOf(TextStyle Function(TextTheme) style) async {
      await app.settle();
      await tester.pumpAndSettle();
      expect(brokenWords(tester), isEmpty);
      final paragraph = tester.renderObject<RenderParagraph>(
        find.descendant(
          of: find.byWidgetPredicate(
            (widget) =>
                widget is Text &&
                widget.data!.replaceAll('\u200B', '').startsWith(login),
          ),
          matching: find.byType(RichText),
        ),
      );
      final text = paragraph.text.toPlainText();
      final size = style(
        Theme.of(tester.element(find.byType(Scaffold).last)).textTheme,
      ).fontSize!;
      expect(
        paragraph.textScaler.scale(paragraph.text.style!.fontSize!),
        2 * size,
      );

      final tops = <double, String>{};
      for (var index = 0; index < text.indexOf('example') + 7; index++) {
        if (text[index] == '\u200B') continue;

        final top = paragraph
            .getBoxesForSelection(
              TextSelection(baseOffset: index, extentOffset: index + 1),
            )
            .single
            .top;
        tops[top] = (tops[top] ?? '') + text[index];
      }

      return tops.values.toList();
    }

    await app.tap(find.text('Настройки'));
    await app.waitFor(find.textContaining('Включите, чтобы ответить'));
    expect(await linesOf((theme) => theme.bodySmall!), [
      'bartholomew.',
      'longlogin@',
      'example',
    ]);

    await app.tap(find.text('Общие расходы'));
    await app.tap(find.text('Ответить'));
    await app.waitFor(find.byType(PairsScreen));
    expect(await linesOf((theme) => theme.titleMedium!), [
      'bartholomew.',
      'longlogin@',
      'example',
    ]);
  });

  testApp('an answer that got lost is there when the data comes', (
    tester,
    app,
  ) async {
    app.server.addPair('sam', PairStatus.invited, isInviter: false);
    await app.openPairs();
    app.server.losesAnswerTo = 'POST /v1/commands';
    await app.tap(find.text('Accept'));
    await app.waitFor(find.text('you are linked'));
    await app.settle();

    expect(find.text('Server unavailable'), findsNothing);
    expect(app.server.applied, hasLength(1));
  });

  testApp('a refusal goes away when another device has invited again', (
    tester,
    app,
  ) async {
    final id = app.server.addPair('max', PairStatus.declined);
    await app.openPairs();
    app.server.commandRefusal = ('userNotFound', const {});
    await app.tap(find.text('Invite again'));
    await app.waitFor(find.text('User not found'));

    app.server.setPairStatus(id, PairStatus.invited);
    await app.waitFor(find.textContaining('waiting for an answer'));
    expect(find.text('User not found'), findsNothing);
  });

  testApp('another answer from another device is not an error', (
    tester,
    app,
  ) async {
    final id = app.server.addPair('sam', PairStatus.invited, isInviter: false);
    await app.openPairs();
    app.server.pairs[id] = {
      ...app.server.pairs[id]!,
      'status': PairStatus.declined.name,
    };
    await app.tap(find.text('Accept'));

    await app.waitFor(
      find.text('This invitation does not wait for an answer any more'),
    );
    app.server.change();
    await app.waitUntil(() => find.text('Accept').evaluate().isEmpty);
    expect(app.server.applied, isEmpty);
  });

  testApp('S-23e: a declined invitation is said, and can be sent again', (
    tester,
    app,
  ) async {
    app.server.addPair('max', PairStatus.declined);
    await app.openPairs();
    expect(find.text('max'), findsOneWidget);
    expect(find.text('invitation sent on Dec 20'), findsOneWidget);
    expect(find.text('declined'), findsOneWidget);

    await app.tap(find.text('Invite again'));
    await app.waitFor(find.text('waiting for an answer, sent on Dec 24'));

    await app.waitFor(find.text('The invitation is sent'));
    expect(app.lastPayload, {'login': 'max', 'currency': 'EUR'});
    expect(find.text('declined'), findsNothing);
  });

  testApp('a broken link and a deleted account stay in the list', (
    tester,
    app,
  ) async {
    app.server
      ..addPair('sam', PairStatus.active)
      ..addPair(null, PairStatus.broken)
      // This user has declined it.
      ..addPair('kim', PairStatus.declined, isInviter: false);
    await app.openPairs();

    expect(find.text('you are linked'), findsOneWidget);
    expect(find.text('Deleted account'), findsOneWidget);
    expect(find.text('the link is broken'), findsOneWidget);
    expect(find.text('kim'), findsNothing);
  });

  testApp('without a connection nothing can be sent', (tester, app) async {
    app.server
      ..addPair('sam', PairStatus.invited, isInviter: false)
      ..addPair('max', PairStatus.declined);
    await app.openPairs();
    await app.goOffline();
    await app.waitFor(find.text('Server connection needed'));

    for (final button in tester.widgetList<ButtonStyleButton>(
      find.byWidgetPredicate(
        (widget) => widget is FilledButton || widget is TextButton,
      ),
    )) {
      expect(button.enabled, isFalse);
    }
    expect(find.text('max'), findsOneWidget);
  });

  testApp('"More" says what waits, then with how many', (tester, app) async {
    final sam = app.server.addPair('sam', PairStatus.invited, isInviter: false);
    app.server.addPair('kim', PairStatus.active);
    app.turnOnPairs();
    await app.openMore();
    await app.waitFor(find.text('1 invitation waits for your answer'));

    app.server.setPairStatus(sam, PairStatus.active);
    await app.waitFor(find.text('2 joint payers'));
  });

  testApp('AC-201: an invitation is seen while the module is off, and leads to '
      'the answer', (tester, app) async {
    app.server.addPair('sam', PairStatus.invited, isInviter: false);
    await app.openMore();
    final tab = find.descendant(
      of: find.byType(BottomBar),
      matching: find.bySemanticsLabel(
        'More, 1 invitation waits for your answer',
      ),
    );
    expect(tab, findsOneWidget);
    expect(
      find.descendant(of: find.byType(Badge), matching: find.text('1')),
      findsOneWidget,
    );
    expect(find.text('Shared expenses'), findsNothing);
    final settings = find.widgetWithText(Entry, 'Settings');
    expect(
      find.descendant(
        of: settings,
        matching: find.text(
          'Invitation to shared expenses: turn the module on',
        ),
      ),
      findsOneWidget,
    );

    await app.tap(find.text('Settings'));
    await app.waitFor(find.byType(SettingsScreen));
    await app.waitFor(find.text('sam invites you. Turn it on to answer'));
    app.server.addPair('kim', PairStatus.invited, isInviter: false);
    app.server.change();
    await app.waitFor(
      find.text('2 invitations wait for your answer. Turn it on to answer'),
    );
    expect(find.text('Answer'), findsNothing);
    await app.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: settings,
        matching: find.text(
          '2 invitations to shared expenses: turn the module on',
        ),
      ),
      findsOneWidget,
    );

    app
      ..turnOnPairs()
      ..server.change();
    await app.waitFor(find.text('Shared expenses'));
    expect(
      find.descendant(
        of: settings,
        matching: find.textContaining('turn the module on'),
      ),
      findsNothing,
    );

    await app.tap(find.text('Shared expenses'));
    await app.waitFor(find.byType(PairsScreen));
    await app.tap(find.bySemanticsLabel('Accept: sam'));
    await app.waitFor(find.text('you are linked'));
    await app.settle();
    await app.tap(find.bySemanticsLabel('Decline: kim'));
    await app.waitUntil(() => find.text('kim').evaluate().isEmpty);
    await app.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(
      find.descendant(of: find.byType(Badge), matching: find.text('0')),
      findsNothing,
    );
    expect(find.bySemanticsLabel('More'), findsWidgets);
  });

  testApp('an invitation is answered from the settings', (tester, app) async {
    final kim = app.server.addPair('kim', PairStatus.invited, isInviter: false);
    app.server.addPair('sam', PairStatus.invited, isInviter: false);
    app.turnOnPairs();
    await app.openMore();
    await app.tap(find.text('Settings'));
    await app.waitFor(find.text('2 invitations wait for your answer'));
    app.server.setPairStatus(kim, PairStatus.broken);
    await app.waitFor(find.text('sam invites you'));

    await app.tap(find.text('Answer'));
    await app.waitFor(find.byType(PairsScreen));
    await app.settle();
    // The switch is as it was.
    expect(app.server.applied, isEmpty);
    await app.tap(find.text('Accept'));
    await app.waitFor(find.text('you are linked'));

    await app.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.byType(SettingsScreen), findsOneWidget);
    expect(find.text('Answer'), findsNothing);
    expect(
      tester
          .widget<ModuleSwitch>(
            find.widgetWithText(ModuleSwitch, 'Shared expenses'),
          )
          .value,
      isTrue,
    );
  });

  testApp('the joint payers are named beside the modules only with a link', (
    tester,
    app,
  ) async {
    const text = 'Your joint payers keep the shared ledger.';
    final sam = app.server.addPair('sam', PairStatus.broken);
    await app.openMore();
    await app.tap(find.text('Settings'));
    await app.waitFor(find.textContaining('A module that is off hides'));
    expect(find.textContaining(text), findsNothing);

    app.server.setPairStatus(sam, PairStatus.active);
    await app.waitFor(find.textContaining(text));
  });

  group('AC-46: the module is turned off on another device,', () {
    const off = 'The module “Shared expenses” is off';

    testApp('the list hides everything until it is back', (tester, app) async {
      app.server.addPair('sam', PairStatus.active);
      await app.openPairs();

      app.turnOffPairs();
      await app.waitFor(find.text(off));
      expect(find.text('sam'), findsNothing);
      expect(find.text('Invite'), findsNothing);

      app.turnOnPairs();
      app.server.change();
      await app.waitFor(find.text('sam'));
      expect(find.text('you are linked'), findsOneWidget);

      app.turnOffPairs();
      await app.waitFor(find.text(off));
      await app.tap(find.byTooltip('Back'));
      await app.waitFor(find.text('Accounts'));
      await app.settle();
      expect(find.text('Shared expenses'), findsNothing);
    });

    testApp('the form keeps what was typed', (tester, app) async {
      await app.openPairs();
      await openForm(app);
      await tester.enterText(app.field('Login of the other person'), 'sam');
      app.turnOffPairs();
      await app.waitFor(find.text(off));
      expect(app.canSubmit, isFalse);

      app.turnOnPairs();
      app.server.change();
      await app.waitFor(find.text('sam'));

      // The server knows it before this device.
      app.server.commandRefusal = (
        'moduleDisabled',
        const {'module': 'sharedExpenses'},
      );
      await app.submit();
      await app.waitFor(find.text(off));
      expect(app.server.pairs, isEmpty);
    });
  });
}
