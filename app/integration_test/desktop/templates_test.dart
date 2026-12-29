import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../test/support/test_storage.dart';
import 'file_dialogs.dart';
import 'support.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  // Not the settings and the keyring of whoever runs the tests.
  late TestStorage storage;

  setUp(() => storage = TestStorage());
  tearDown(() => storage.delete());

  testWidgets(
    'S-18 a template made from a text is synced, saved to a file and '
    'read from it for an account',
    // The device that runs the tests without a window calls itself Android.
    variant: TargetPlatformVariant.only(TargetPlatform.linux),
    (tester) async {
      final client = http.Client();
      addTearDown(client.close);
      final dialogs = FileDialogs.install();
      addTearDown(dialogs.remove);
      final login = 'alex-${SecureRandomSource().uuid()}';
      final other = await seed(client, login);

      /// What another device of the user gets.
      Future<List<Map<String, Object?>>> rows(String entity) async => [
        for (final change in (await other.sync(
          0,
          todayOfUser(),
          Duration.zero,
        )).changes)
          if (change.entity == entity && change.op == ChangeOp.upsert)
            change.row!,
      ];
      Future<void> tap(Finder finder) async {
        await waitFor(tester, finder);
        // A message is over the lower part of the screen.
        while (find.byType(SnackBar).evaluate().isNotEmpty) {
          await tester.pump(const Duration(milliseconds: 50));
        }
        // In a low window it is under the edge.
        await tester.ensureVisible(finder);
        await tester.pumpAndSettle();
        await tester.tap(finder);
        await tester.pumpAndSettle();
      }

      Future<void> type(String label, String text) async {
        await waitFor(tester, field(label));
        await tester.enterText(field(label), text);
        await tester.pump();
      }

      await openApp(tester, login);
      await tap(find.text('More'));
      await tap(find.text('Templates'));
      await tap(find.text('New template'));
      await tap(find.text('Continue'));
      await type(
        'Text of the notification',
        'Purchase 23.60 EUR at Grocery Store. Available 1,684.20 EUR',
      );
      await tap(find.text('Use this text'));
      await waitFor(tester, find.text('-23.60'));
      expect(find.text('Grocery Store'), findsOneWidget);

      // A change of a field is seen at once.
      await type('Right after an amount', 'PLN');
      await waitFor(tester, find.text('Not recognized'));
      await type('Right after an amount', 'EUR');
      await waitFor(tester, find.text('-23.60'));

      await type('App', 'com.example.bank');
      await tap(find.text('Save the template'));
      await waitFor(tester, find.text('The template is saved'));
      final saved = await rows('templates');
      final sent = jsonEncode(saved);
      expect(saved, hasLength(1));
      for (final word in ['Grocery', '23.60', '1,684']) {
        expect(sent, isNot(contains(word)));
      }

      await tap(find.text('com.example.bank'));
      await waitFor(tester, find.text('-23.60'));
      await tap(find.text('Export to a file'));
      await tap(find.text('Save the file'));
      await waitFor(tester, find.text('The file is saved'));
      final file = dialogs.savedAs('com.example.bank.json')!;
      final content = utf8.decode(file);
      for (final word in [
        'Grocery',
        '23.60',
        '1,684',
        'Card',
        saved.single['id']! as String,
      ]) {
        expect(content, isNot(contains(word)));
      }

      await tap(find.text('Delete the template'));
      await tap(find.text('Delete'));
      await waitFor(tester, find.text('No templates yet'));
      expect(await rows('templates'), isEmpty);

      // The next user reads the app with it.
      dialogs.choose('bank.json', file);
      await tap(find.text('Import from a file'));
      await waitFor(tester, find.text('Use it for the account'));
      await tap(find.text('Add the template'));
      await waitFor(tester, find.text('The template is added'));
      await waitFor(tester, find.text('Card'));
      final imported = (await rows('templates')).single;
      expect(imported['body'], saved.single['body']);
      expect(
        (await rows('notification_sources')).single,
        allOf(
          containsPair('template_id', imported['id']),
          containsPair('package', 'com.example.bank'),
        ),
      );

      await closeApp(tester);
    },
    timeout: const Timeout(Duration(minutes: 5)),
  );
}
