import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../test/support/test_storage.dart';
import 'support.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  // Not the settings and the keyring of whoever runs the tests.
  late TestStorage storage;

  setUp(() => storage = TestStorage());
  tearDown(() => storage.delete());

  testWidgets('S-23 users are linked and see only the pair', (tester) async {
    final client = http.Client();
    addTearDown(client.close);
    final alex = 'alex-${SecureRandomSource().uuid()}';
    final sam = 'sam-${SecureRandomSource().uuid()}';
    final kim = 'kim-${SecureRandomSource().uuid()}';
    final own = await seed(client, alex);
    final other = await seed(client, sam);
    final third = await seed(client, kim);
    CommandId id() => CommandId.random(SecureRandomSource());

    for (final user in [other, third]) {
      await user.command(
        UpdateSettings(
          id(),
          module: (module: Module.sharedExpenses, isOn: true),
        ),
      );
    }

    for (final user in [own, third]) {
      await user.command(
        UpdateSettings(
          id(),
          module: (module: Module.secondCurrency, isOn: true),
          secondCurrency: currencies['CZK'],
        ),
      );
    }

    // The module of the first user is off.
    await third.command(
      InvitePartner(id(), login: alex, currency: currencies['CZK']),
    );

    /// What the other user has of [entity].
    Future<List<Map<String, Object?>>> rowsOf(String entity) async => [
      for (final change in (await other.sync(
        0,
        todayOfUser(),
        Duration.zero,
      )).changes)
        if (change.entity == entity) ?change.row,
    ];
    Future<void> tap(Finder finder) async {
      await waitFor(tester, finder);
      await tester.ensureVisible(finder);
      await tester.pumpAndSettle();
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    await openApp(tester, alex);
    await waitFor(tester, find.text('You can spend'));
    await tap(find.text('More'));
    expect(find.text('Shared expenses'), findsNothing);
    await waitFor(
      tester,
      find.text('Invitation to shared expenses: turn the module on'),
    );
    await tap(find.text('Settings'));
    await waitFor(tester, find.text('$kim invites you. Turn it on to answer'));
    await tap(find.text('Shared expenses'));
    await waitFor(
      tester,
      find.byWidgetPredicate((widget) => widget is Switch && widget.value),
    );
    await tap(find.text('Answer'));
    await waitFor(tester, find.text(kim));
    expect(find.text('The ledger will be in CZK'), findsOneWidget);
    await tap(find.text('Accept'));
    await waitFor(tester, find.text('you are linked'));

    // The message covers the button.
    while (find.byType(SnackBar).evaluate().isNotEmpty) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    await tap(find.widgetWithText(FilledButton, 'Invite'));
    await tester.enterText(field('Login of the other person'), sam);
    await tester.pumpAndSettle();
    // The other one has only the main one of both.
    await tap(find.text('CZK Kč'));
    await tap(find.widgetWithText(FilledButton, 'Send the invitation'));
    await waitFor(
      tester,
      find.textContaining('This person does not have CZK in the app.'),
    );
    expect(await rowsOf('pairs'), isEmpty);
    await tap(find.text('EUR €'));
    await tap(find.widgetWithText(FilledButton, 'Send the invitation'));
    await waitFor(tester, find.textContaining('waiting for an answer'));
    expect(find.text(sam), findsOneWidget);

    final invitation = (await rowsOf('pairs')).single;
    expect(
      invitation,
      allOf([
        containsPair('partner', alex),
        containsPair('status', 'invited'),
        containsPair('is_inviter', false),
        containsPair('currency', 'EUR'),
      ]),
    );
    await other.command(
      AnswerInvitation(
        id(),
        pairId: invitation['id']! as String,
        accept: true,
        currency: currencies['EUR'],
      ),
    );

    // It comes by itself.
    while (find.textContaining('waiting for an answer').evaluate().isNotEmpty) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    expect(find.text(sam), findsOneWidget);
    expect(find.text('you are linked'), findsNWidgets(2));
    expect((await rowsOf('pairs')).single['status'], 'active');
    // Nothing else of the first user: one account each, of their own.
    expect(await rowsOf('accounts'), hasLength(1));
    expect((await rowsOf('users')).single['login'], sam);

    await tap(find.text(kim));
    await waitFor(tester, find.text('Balance, CZK'));
    await tap(find.byTooltip('Back'));

    await tap(find.byTooltip('Back'));
    await tap(find.byTooltip('Back'));
    expect(find.text('2 joint payers'), findsOneWidget);
    await closeApp(tester);
  }, timeout: const Timeout(Duration(minutes: 5)));
}
