// The letters and edges of another system differ: pictures are made on Linux.
@TestOn('linux')
@Tags(['golden'])
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vektor_app/main.dart';

import '../support/app_harness.dart';
import 'key_screens.dart';

/// To make the pictures again, run the workflow `ci` by hand with
/// `update_goldens` and take them from its artifact.
void main() {
  for (final screen in KeyScreen.values) {
    for (final (window, width) in [('', 390.0), ('_desktop', 1920.0)]) {
      for (final (mode, brightness) in [
        ('', Brightness.light),
        ('_dark', Brightness.dark),
      ]) {
        final name = '${screen.picture}$window$mode';

        testApp(name, (tester, app) async {
          await screen.open(app, width: width, brightness: brightness);

          await expectLater(
            find.byType(VektorApp),
            matchesGoldenFile('$name.png'),
          );
        });
      }
    }
  }
}
