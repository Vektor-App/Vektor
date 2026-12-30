import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vektor_app/src/local/auth.dart';
import 'package:vektor_app/src/local/original_notification.dart';
import 'package:vektor_app/src/ui/app_scope.dart';
import 'package:vektor_core/vektor_core.dart';
import 'package:vektor_sync/vektor_sync.dart';

import '../../test/support/test_storage.dart';
import 'support.dart';

/// The way of the app to the server, which can be cut.
class _Network {
  _Network._(this._listener) {
    _listener.listen(_accept);
  }

  static Future<_Network> start() async =>
      _Network._(await ServerSocket.bind(InternetAddress.loopbackIPv4, 0));

  final ServerSocket _listener;
  final _sockets = <Socket>{};
  var _isOnline = true;

  String get address => 'http://localhost:${_listener.port}';

  set isOnline(bool value) {
    _isOnline = value;
    if (value) return;

    for (final socket in _sockets) {
      socket.destroy();
    }
    _sockets.clear();
  }

  Future<void> close() async {
    isOnline = false;
    await _listener.close();
  }

  Future<void> _accept(Socket app) async {
    if (!_isOnline) return app.destroy();

    final url = Uri.parse(serverAddress);
    final server = await Socket.connect(url.host, url.port);
    _sockets.addAll([app, server]);
    unawaited(_pipe(app, server));
    unawaited(_pipe(server, app));
  }

  Future<void> _pipe(Socket from, Socket to) async {
    try {
      await to.addStream(from);
    } on SocketException {
      // The connection was cut.
    } finally {
      from.destroy();
      to.destroy();
    }
  }
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  // Not the settings and the keyring of whoever runs the tests.
  late TestStorage storage;
  late String login;
  late _Network network;
  late http.Client client;

  setUp(() async {
    storage = TestStorage();
    login = 'alex-${SecureRandomSource().uuid()}';
    network = await _Network.start();
    client = http.Client();
  });
  tearDown(() async {
    client.close();
    await network.close();
    storage.delete();
  });

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pump();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Future<void> goOffline(WidgetTester tester) async {
    network.isOnline = false;
    await waitFor(tester, find.text('offline'));
  }

  /// Saves an expense, of another account than the one that is chosen first.
  Future<void> spend(
    WidgetTester tester,
    String amount, {
    (String chosen, String next)? account,
  }) async {
    await tap(tester, find.byTooltip('Add an expense or income'));
    await waitFor(tester, find.text('Amount'));
    await tester.enterText(find.byType(TextField), amount);
    await tester.pump();
    if (account case (final chosen, final next)) {
      await tap(tester, find.text(chosen));
      await tap(tester, find.text(next).last);
    }
    await tap(tester, find.text('Save'));
    await waitFor(tester, find.byTooltip('Add an expense or income'));
  }

  /// What the server has left until the payout.
  Future<int> untilPayout(ApiClient other) async {
    final batch = await other.sync(0, LocalDate(2026, 12, 24), Duration.zero);

    return batch.feed!.canSpend.untilPayout.minor;
  }

  testWidgets('S-2j a sign-out with unsent records asks first', (tester) async {
    final other = await seed(client, login);
    await openApp(tester, login, address: network.address);
    await waitFor(tester, find.text('1,000.00'));
    await goOffline(tester);
    for (final amount in ['10', '20', '30']) {
      await spend(tester, amount);
    }
    await waitFor(tester, find.text('940.00'));

    Future<void> signOut() async {
      await tap(tester, find.text('More').last);
      await tap(tester, find.text('Data and account'));
      await tap(tester, find.text('Sign out'));
    }

    await signOut();
    await waitFor(tester, find.text('3 unsent records will be lost'));
    await tap(tester, find.text('Stay signed in'));
    await tap(tester, find.byTooltip('Back'));
    expect(await untilPayout(other), 100000);

    network.isOnline = true;
    await tap(tester, find.text('Feed').last);
    while (find.textContaining('Provisional').evaluate().isNotEmpty) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(find.text('940.00'), findsNWidgets(2));
    expect(await untilPayout(other), 94000);

    // Nothing is lost, so nothing is asked.
    await signOut();
    await waitFor(tester, find.text('Server address'));
    expect(find.textContaining('will be lost'), findsNothing);
    await closeApp(tester);
  }, timeout: const Timeout(Duration(minutes: 5)));

  testWidgets('S-2k a session ended elsewhere takes everything with it', (
    tester,
  ) async {
    final other = await seed(client, login);
    await openApp(tester, login, address: network.address);
    await waitFor(tester, find.text('1,000.00'));
    final auth = AppScope.of(tester.element(find.byType(Navigator))).auth;
    final SignedIn(:session) = auth.state as SignedIn;
    CommandId id() => CommandId.random(SecureRandomSource());
    await goOffline(tester);
    await spend(tester, '10');
    await waitFor(tester, find.text('990.00'));
    // As the capture does.
    final original = OriginalNotification(
      sourceRef: id().value,
      package: 'com.example.bank',
      key: 'key',
      text: 'Purchase 23.60 EUR at Grocery Store',
      postedAt: DateTime.now().toUtc(),
      isRecognized: false,
    );
    await session.db.saveOriginal(
      original,
      RecordNotification(
        id(),
        sourceRef: original.sourceRef,
        notificationKey: OriginalNotification.hashOf(original.key),
        package: original.package,
        postedAt: original.postedAt,
      ),
    );
    expect(await session.db.countUnsent(), 2);
    expect(storage.databases, isNotEmpty);

    // On another device.
    final sessions = (await other.sync(
      0,
      todayOfUser(),
      Duration.zero,
    )).changes.where((change) => change.entity == 'sessions');
    await other.command(
      TerminateSession(
        id(),
        sessionId: sessions
            .firstWhere(
              (change) => change.row!['device_id'] == storage.deviceId,
            )
            .id,
      ),
    );
    network.isOnline = true;

    await waitFor(tester, find.text('Server address'));
    expect(storage.databases, isEmpty);
    expect(storage.keyring, isEmpty);
    expect(await untilPayout(other), 100000);
    await closeApp(tester);
  }, timeout: const Timeout(Duration(minutes: 5)));

  testWidgets('S-28b a refused record is shown, the others are sent', (
    tester,
  ) async {
    final other = await seed(client, login);
    final eur = currencies['EUR']!;
    CommandId id() => CommandId.random(SecureRandomSource());
    final created = await other.command(
      CreateAccount(
        id(),
        name: 'Old card',
        type: AccountType.everyday,
        currencyRole: CurrencyRole.primary,
        balance: Money(50000, eur),
      ),
    );
    await openApp(tester, login, address: network.address);
    await waitFor(tester, find.text('500.00'));
    await goOffline(tester);
    await spend(tester, '10');
    await spend(tester, '20', account: ('Card', 'Old card'));
    await spend(tester, '30', account: ('Old card', 'Card'));
    await waitFor(tester, find.text('480.00'));

    // Meanwhile, on another device.
    await other.command(
      DeleteAccount(
        id(),
        accountId: (created.result! as Map)['accountId'] as String,
      ),
    );
    network.isOnline = true;

    const refused = 'Not sent: the account was deleted or archived';
    await waitFor(tester, find.text(refused));
    expect(find.textContaining('-20.00, today'), findsOneWidget);
    await waitFor(tester, find.text('960.00'));
    while (find.textContaining('Provisional').evaluate().isNotEmpty) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(find.text('960.00'), findsNWidgets(2));
    expect(await untilPayout(other), 96000);

    await tap(tester, find.text('Discard'));
    await waitFor(tester, find.text('Discard the record?'));
    await tap(tester, find.text('Discard'));
    while (find.text(refused).evaluate().isNotEmpty) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    await closeApp(tester);
  }, timeout: const Timeout(Duration(minutes: 5)));
}
