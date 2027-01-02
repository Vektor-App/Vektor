import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vektor_app/src/ui/logo.dart';

import '../support/palettes.dart';

void main() {
  for (final (:name, palette: _, :mode, :theme) in paletteVariants) {
    final roles = rolesOf(theme);
    final (tile, road) = mode == 'light'
        ? ('accent', 'onAccent')
        : ('accentSoft', 'accent');

    testWidgets('the mark takes the colours of the theme, $name', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: const Center(child: Logo(size: 52)),
        ),
      );

      expect(
        find.byType(Logo),
        paints
          ..rrect(color: roles[tile])
          ..line()
          ..line(color: roles[road])
          ..circle(color: roles['sun']),
      );
    });
  }
}
