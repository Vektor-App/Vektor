import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vektor_app/src/ui/logo.dart';
import 'package:vektor_app/src/ui/theme.dart';

void main() {
  for (final (name, theme, tile, road, payout) in [
    ('light', lightTheme, 0xFF6D2460, 0xFFFFFFFF, 0xFFFFC95C),
    ('dark', darkTheme, 0xFF4A2B47, 0xFFF2B5E1, 0xFFF5BC4B),
  ]) {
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
          ..rrect(color: Color(tile))
          ..line()
          ..line(color: Color(road))
          ..circle(color: Color(payout)),
      );
    });
  }
}
