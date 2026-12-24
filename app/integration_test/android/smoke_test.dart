import 'package:material_ui/material_ui.dart';
import 'package:patrol/patrol.dart';
import 'package:vektor_app/main.dart' as app;
import 'package:vektor_core/vektor_core.dart';

void main() {
  // Only the server can tell that the login is wrong.
  patrolTest('app starts on the emulator and asks the server', ($) async {
    await app.main();
    await $.pump();

    for (final (i, text) in [
      const String.fromEnvironment('VEKTOR_SERVER_URL'),
      'nobody-${SecureRandomSource().uuid()}',
      'wrong password',
    ].indexed) {
      await $(TextField).at(i).enterText(text);
    }
    await $('Sign in').tap();

    await $('Wrong login or password').waitUntilVisible();
  });
}
