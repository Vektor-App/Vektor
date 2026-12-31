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

  testWidgets('S-23 two users are linked and see only the pair', (
    tester,
  ) async {
    final client = http.Client();
    addTearDown(client.close);
    final alex = 'alex-${SecureRandomSource().uuid()}';
    final sam = 'sam-${SecureRandomSource().uuid()}';
    await seed(client, alex);
    final other = await seed(client, sam);
    CommandId id() => CommandId.random(SecureRandomSource());
    await other.command(
      UpdateSettings(id(), module: (module: Module.sharedExpenses, isOn: true)),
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
    await tap(find.text('Settings'));
    await tap(find.text('Shared expenses'));
    await waitFor(
      tester,
      find.byWidgetPredicate((widget) => widget is Switch && widget.value),
    );
    await tap(find.byTooltip('Back'));

    await tap(find.text('Shared expenses'));
    await waitFor(tester, find.text('No joint payers yet'));
    await tap(find.widgetWithText(FilledButton, 'Invite'));
    await tester.enterText(field('Login of the other person'), sam);
    await tester.pumpAndSettle();
    await tap(find.widgetWithText(FilledButton, 'Send the invitation'));
    await waitFor(tester, find.textContaining('invitation sent on '));
    expect(find.text(sam), findsOneWidget);

    final invitation = (await rowsOf('pairs')).single;
    expect(
      invitation,
      allOf([
        containsPair('partner', alex),
        containsPair('status', 'invited'),
        containsPair('is_inviter', false),
      ]),
    );
    await other.command(
      AnswerInvitation(id(), pairId: invitation['id']! as String, accept: true),
    );

    // It comes by itself.
    await waitFor(tester, find.text('you are linked'));
    expect(find.text(sam), findsOneWidget);
    expect(find.textContaining('invitation sent on '), findsNothing);
    expect((await rowsOf('pairs')).single['status'], 'active');
    // Nothing else of the first user: one account each, of their own.
    expect(await rowsOf('accounts'), hasLength(1));
    expect((await rowsOf('users')).single['login'], sam);

    await tap(find.byTooltip('Back'));
    expect(find.text('1 joint payer'), findsOneWidget);
    await closeApp(tester);
  }, timeout: const Timeout(Duration(minutes: 5)));
}
