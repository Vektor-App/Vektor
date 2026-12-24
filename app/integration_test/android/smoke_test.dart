import 'package:patrol/patrol.dart';
import 'package:vektor_app/main.dart' as app;

void main() {
  patrolTest('app starts on the emulator and shows "server is up"', ($) async {
    await app.main();

    await $('server is up').waitUntilVisible();
  });
}
