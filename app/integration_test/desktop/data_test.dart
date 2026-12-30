import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vektor_app/src/local/time_zone.dart';
import 'package:vektor_core/vektor_core.dart';
import 'package:vektor_sync/vektor_sync.dart';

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
    'S-27 the data is saved to a file, then the account is deleted and this '
    'device is wiped',
    // The device that runs the tests without a window calls itself Android.
    variant: TargetPlatformVariant.only(TargetPlatform.linux),
    (tester) async {
      final client = http.Client();
      addTearDown(client.close);
      final dialogs = FileDialogs.install();
      addTearDown(dialogs.remove);
      final login = 'alex-${SecureRandomSource().uuid()}';
      final other = await seed(client, login);
      Future<void> tap(Finder finder) async {
        await waitFor(tester, finder);
        // In a low window it is under the edge.
        await tester.ensureVisible(finder);
        await tester.pumpAndSettle();
        await tester.tap(finder);
        await tester.pumpAndSettle();
      }

      await openApp(tester, login);
      await tap(find.text('More'));
      await tap(find.text('Data and account'));
      await tap(find.text('Delete your Vektor account'));
      await waitFor(tester, find.text('This cannot be undone'));
      expect(find.textContaining('up to 15 days'), findsOneWidget);

      await tap(find.text('Export the data first'));
      await waitFor(tester, find.text('The file is saved'));
      final file = jsonDecode(
        utf8.decode(
          dialogs.savedAs('vektor-export-${dayOf(DateTime.now())}.json')!,
        ),
      ) as Map;
      expect(file['formatVersion'], 1);
      expect(file['accounts'], hasLength(1));

      await tap(find.text('Delete your Vektor account'));
      await waitFor(tester, field('Password'));
      await tester.enterText(field('Password'), seededPassword);
      await tester.pump();
      await tap(find.byType(FilledButton));
      await waitFor(tester, find.text('Server address'));
      expect(find.text('Your Vektor account is deleted'), findsOneWidget);

      expect(storage.databases, isEmpty);
      expect(storage.keyring, isEmpty);
      // The other device erases its data, and nobody can sign in.
      await expectLater(
        other.sync(0, todayOfUser(), Duration.zero),
        throwsA(isA<SessionTerminated>()),
      );
      await expectLater(
        signIn(client, login, seededPassword),
        throwsA(
          isA<DomainError>().having(
            (error) => error.code,
            'code',
            DomainErrorCode.wrongCredentials,
          ),
        ),
      );

      await closeApp(tester);
    },
  );
}
