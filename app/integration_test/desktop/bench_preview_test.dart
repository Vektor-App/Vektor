import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vektor_app/src/import/statement_import.dart';
import 'package:vektor_app/src/local/auth.dart';
import 'package:vektor_app/src/local/time_zone.dart';
import 'package:vektor_app/src/ui/app_scope.dart';
import 'package:vektor_app/testing.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../test/support/test_storage.dart';
import 'support.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  // Not the settings and the keyring of whoever runs the tests.
  late TestStorage storage;

  setUp(() => storage = TestStorage());
  tearDown(() => storage.delete());

  testWidgets('bench_preview_1000_lines', (tester) async {
    final client = http.Client();
    addTearDown(client.close);
    final login = 'alex-${SecureRandomSource().uuid()}';
    final other = await seed(client, login);
    await other.command(
      SaveTemplate(
        CommandId.random(SecureRandomSource()),
        template: Template.fromJson(const {
          'kind': 'statement',
          'fileType': 'csv',
          'header': 'Date;Text;Amount',
          'encoding': 'utf8',
          'separator': 'semicolon',
          'decimal': 'point',
          'dateFormat': 'yyyy-MM-dd',
          'date': 1,
          'description': [2],
          'amount': 3,
          'sign': 'minusIsExpense',
        }),
      ),
    );
    final today = todayOfUser();
    // Of the last 100 days, ten a day: some are large, some are the same.
    final lines = [
      for (var i = 0; i < 1000; i++)
        '${_dayBefore(today, i ~/ 10)};Shop ${i % 40};-${1 + i * 7 % 300}.50',
    ];

    await openApp(tester, login);
    await waitFor(tester, find.text('Card'));
    final scope = AppScope.of(tester.element(find.byType(Navigator)));
    final session = (scope.auth.state as SignedIn).session;
    final import = StatementImport(session, scope.parser);
    final files = FakeFileAccess()
      ..next = (
        name: 'statement.csv',
        bytes: utf8.encode(['Date;Text;Amount', ...lines].join('\n')),
      );
    final file = await files.pick(['csv']);
    final accountId = (await session.data.accounts.first).single.id;

    final watch = Stopwatch()..start();
    await import.preview(file!, accountId: accountId);
    watch.stop();

    final shown = import.state.value as StatementPreview;
    expect(shown.result!.lines, hasLength(1000));
    // For the log of CI.
    debugPrint('A preview of 1,000 lines took ${watch.elapsedMilliseconds} ms');
    expect(watch.elapsed, lessThanOrEqualTo(const Duration(seconds: 10)));

    await closeApp(tester);
  }, timeout: const Timeout(Duration(minutes: 5)));
}

LocalDate _dayBefore(LocalDate day, int days) =>
    dayOf(DateTime.utc(day.year, day.month, day.day - days));
