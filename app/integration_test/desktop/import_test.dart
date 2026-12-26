import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:integration_test/integration_test.dart';
import 'package:vektor_core/vektor_core.dart';
import 'package:vektor_sync/vektor_sync.dart';

import '../../test/support/test_storage.dart';
import 'file_dialogs.dart';
import 'support.dart';

const _header = 'Date;Text;Amount';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  // Not the settings and the keyring of whoever runs the tests.
  late TestStorage storage;
  late FileDialogs dialogs;
  late http.Client client;
  late String login;

  setUp(() {
    login = 'alex-${SecureRandomSource().uuid()}';
    storage = TestStorage();
    dialogs = FileDialogs.install();
    client = http.Client();
  });
  tearDown(() {
    client.close();
    dialogs.remove();
    storage.delete();
  });

  CommandId id() => CommandId.random(SecureRandomSource());
  Future<SyncBatch> sync(ApiClient device) =>
      device.sync(0, todayOfUser(), Duration.zero);

  /// The rows of [entity] that the server has.
  Future<List<Map<String, Object?>>> rowsOf(
    ApiClient device,
    String entity,
  ) async => [
    for (final change in (await sync(device)).changes)
      if (change.entity == entity) ?change.row,
  ];

  Future<void> saveTemplate(ApiClient device) => device.command(
    SaveTemplate(
      id(),
      template: const StatementTemplate(
        fileType: StatementFileType.csv,
        header: _header,
        encoding: TextEncoding.utf8,
        separator: ColumnSeparator.semicolon,
        decimal: DecimalSign.point,
        dateFormat: 'yyyy-MM-dd',
        date: 1,
        description: [2],
        amount: 3,
        sign: AmountSign.minusIsExpense,
        balanceAfter: 'Closing balance',
      ),
    ),
  );

  Future<void> tap(WidgetTester tester, String text) async {
    await waitFor(tester, find.text(text));
    await tester.ensureVisible(find.text(text).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text(text).last);
    await tester.pump();
  }

  /// Signs in and chooses the file with [rows].
  Future<void> openFile(WidgetTester tester, List<String> rows) async {
    dialogs.choose('december.csv', utf8.encode([_header, ...rows].join('\n')));
    await openApp(tester, login);
    await waitFor(tester, find.text('You can spend'));
    await tap(tester, 'More');
    await tap(tester, 'Import a statement');
    await waitFor(tester, find.text('Card'));
    await tap(tester, 'Choose a file');
    await waitFor(tester, find.text('Check the statement'));
  }

  testWidgets('S-17 97 lines of a statement are imported, 3 are left out', (
    tester,
  ) async {
    final other = await seed(client, login);
    await saveTemplate(other);
    final today = todayOfUser();
    await openFile(tester, [
      for (var i = 1; i <= 100; i++)
        switch (i) {
          10 => '$today;Commission;',
          50 => '2026-13-01;Bus;-1.00',
          90 => '$today;Shop;1.00 USD',
          _ => '$today;Shop $i;-$i.00',
        },
      'Closing balance;;500.00',
    ]);

    expect(find.text('97'), findsOneWidget);
    expect(find.text('lines read'), findsOneWidget);
    expect(find.text('3'), findsOneWidget);
    expect(find.text('New 97'), findsOneWidget);
    for (final line in [
      'line 11: no amount',
      'line 51: date not recognized',
      'line 91: another currency',
    ]) {
      await tester.scrollUntilVisible(find.text(line), 200);
      expect(find.text(line), findsOneWidget);
    }
    expect(await rowsOf(other, 'transactions'), isEmpty);

    await tap(tester, 'Import the rest');
    await waitFor(tester, find.text('97 transactions recorded'));

    final batch = await sync(other);
    expect(
      (await rowsOf(
        other,
        'transactions',
      )).where((row) => '${row['merchant']}'.startsWith('Shop')),
      hasLength(97),
    );
    expect(batch.feed!.current.balances.single.available.minor, 50000);
    final file = (await rowsOf(other, 'imports')).single;
    expect((file['file_name'], file['line_count']), ('december.csv', 97));

    await closeApp(tester);
  }, timeout: const Timeout(Duration(minutes: 5)));

  testWidgets('S-19 a notification and its line two days later are merged', (
    tester,
  ) async {
    final other = await seed(client, login);
    await saveTemplate(other);
    final accountId = (await sync(other))
        .feed!
        .current
        .balances
        .single
        .accountId;
    final eur = currencies['EUR']!;
    await other.command(
      SaveNotificationSource(
        id(),
        package: 'com.example.bank',
        appLabel: 'Bank',
        accountId: accountId,
        silenceDays: 3,
        warningHidden: false,
      ),
    );
    await other.command(
      RecordNotification(
        id(),
        sourceRef: SecureRandomSource().uuid(),
        notificationKey: 'a' * 64,
        package: 'com.example.bank',
        postedAt: DateTime.now().toUtc().subtract(const Duration(days: 2)),
        parsed: ParsedNotification(
          amount: Money(-4500, eur),
          merchant: 'Bakery',
        ),
      ),
    );

    await openFile(tester, ['${todayOfUser()};BAKERY 12;-45.00']);
    await waitFor(tester, find.text('Same? 1'));
    await tap(tester, 'Import');
    await tap(tester, '1 possible duplicate to review');
    await waitFor(tester, find.text('BAKERY 12'));
    expect(find.text('Bakery'), findsOneWidget);
    expect(find.text('-45.00'), findsNWidgets(2));

    await tap(tester, 'Merge');
    await waitFor(tester, find.text('-45.00: one transaction'));
    final counted = (await rowsOf(
      other,
      'transactions',
    )).where((row) => row['amount'] == -4500 && row['merged_into'] == null);
    expect(counted, hasLength(1));

    await closeApp(tester);
  }, timeout: const Timeout(Duration(minutes: 5)));
}
