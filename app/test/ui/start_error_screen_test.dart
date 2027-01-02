import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vektor_app/src/local/auth.dart';
import 'package:vektor_app/src/ui/main_screen.dart';
import 'package:vektor_app/src/ui/more/sign_out_screen.dart';
import 'package:vektor_app/src/ui/warning_block.dart';

import '../support/app_harness.dart';

void main() {
  /// Somebody is signed in, and the database cannot be opened at the start.
  Future<List<int>> showBroken(WidgetTester tester, AppHarness app) async {
    final good = await tester.runAsync(() async {
      await app.auth.open();
      await app.auth.signIn(
        serverUrl: serverUrl,
        login: 'alex',
        password: password,
        deviceName: 'Phone',
      );
      final SignedIn(:session) = app.auth.state as SignedIn;
      await session.engine.stop();
      await session.db.close();
      final file = app.storage.databases.single;
      final good = file.readAsBytesSync();
      file.writeAsStringSync('not a database at all ' * 100);

      return good;
    });
    app.restart();
    await app.show();
    expect(find.text('Vektor cannot start'), findsOneWidget);

    return good!;
  }

  testApp('a second try opens the data', (tester, app) async {
    final good = await showBroken(tester, app);
    app.storage.databases.single.writeAsBytesSync(good);

    // Two presses open it once.
    await app.act(() async {
      await tester.tap(find.text('Try again'));
      await tester.tap(find.text('Try again'));
    });

    await app.waitFor(find.byType(MainScreen));
  });

  testApp('on a wide window it is one block in the centre, 480 wide', (
    tester,
    app,
  ) async {
    await showBroken(tester, app);
    tester.view.physicalSize = const Size(1920, 1080);
    await tester.pump();

    final block = tester.getRect(find.byType(WarningBlock));
    expect(block.width, closeTo(480, 0.01));
    expect(block.center.dx, closeTo(960, 0.01));
  });

  testApp('the data is deleted only after the warning', (tester, app) async {
    await showBroken(tester, app);

    await app.tap(find.text('Sign out and delete the data'));
    await app.waitFor(find.byType(SignOutScreen));
    expect(find.text('Unsent records will be lost'), findsOneWidget);
    await app.tap(find.text('Stay signed in'));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Vektor cannot start'), findsOneWidget);
    expect(app.storage.databases, isNotEmpty);

    await app.tap(find.text('Sign out and delete the data'));
    await app.waitFor(find.byType(SignOutScreen));
    await app.tap(find.text('Sign out and lose them'));

    await app.waitFor(find.text('Server address'));
    expect(app.storage.databases, isEmpty);
  });

  testApp('data that could not be deleted can be deleted again', (
    tester,
    app,
  ) async {
    await showBroken(tester, app);
    await tester.runAsync(() => app.storage.setWritable(isWritable: false));

    await app.tap(find.text('Sign out and delete the data'));
    await app.waitFor(find.byType(SignOutScreen));
    await app.tap(find.text('Sign out and lose them'));
    await app.waitFor(find.text('The data is still on this device'));

    await tester.runAsync(() => app.storage.setWritable(isWritable: true));
    await app.tap(find.text('Try again'));
    await app.waitFor(find.text('Server address'));
  });
}
