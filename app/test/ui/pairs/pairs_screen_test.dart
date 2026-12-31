import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vektor_app/src/ui/pairs/invite_screen.dart';
import 'package:vektor_app/src/ui/pairs/pairs_screen.dart';
import 'package:vektor_app/src/ui/screen_layout.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../support/app_harness.dart';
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
    expect(app.canSubmit, isFalse);
    expect(find.text('Enter the login.'), findsOneWidget);
    await tester.enterText(app.field('Login of the other person'), ' sam ');
    await tester.pump();
    await app.submit();
    await app.waitFor(find.byType(PairsScreen));

    expect(app.server.applied.single['type'], 'invitePartner');
    expect(app.lastPayload, {'login': 'sam'});
    expect(find.text('The invitation is sent'), findsOneWidget);
    await app.waitFor(find.text('sam'));
    expect(find.text('invitation sent on Dec 24'), findsOneWidget);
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
      'sam has invited you already: go back and accept it',
    ),
    (
      'S-23b',
      'invitationRejected',
      const {'reason': 'currency'},
      'Only accounts with the same primary currency can be linked',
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
        findsOneWidget,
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
    await app.waitFor(find.text('invitation sent on Dec 24'));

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
        find.text('sam invites you to keep shared expenses'),
        findsOneWidget,
      );
      expect(
        find.text('sam will see only the shared ledger, nothing else.'),
        findsOneWidget,
      );

      await app.tap(find.text(accept ? 'Accept' : 'Decline'));
      await app.waitUntil(() => find.text('Accept').evaluate().isEmpty);
      await app.settle();

      expect(app.server.applied.single['type'], 'answerInvitation');
      expect(app.lastPayload, {'pairId': id, 'accept': accept});
      expect(
        find.text(
          accept
              ? 'You keep shared expenses with sam now'
              : 'The invitation is declined',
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

    expect(app.lastPayload, {'pairId': sam, 'accept': true});
    expect(
      find.text('kim invites you to keep shared expenses'),
      findsOneWidget,
    );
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
      find.text('Only accounts with the same primary currency can be linked'),
    );
    expect(find.text('Accept'), findsOneWidget);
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
    await app.waitFor(find.text('invitation sent on Dec 24'));

    await app.waitFor(find.text('The invitation is sent'));
    expect(app.lastPayload, {'login': 'max'});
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
