import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:vektor_app/main.dart' as app;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('app starts and shows "server is up"', (tester) async {
    await app.main();
    await tester.pump();

    // Real network: the answer comes in real time, not in pumped time.
    while (find.text('connecting').evaluate().isNotEmpty) {
      await tester.pump(const Duration(milliseconds: 50));
    }

    expect(find.text('server is up'), findsOneWidget);
  }, timeout: const Timeout(Duration(seconds: 30)));
}
