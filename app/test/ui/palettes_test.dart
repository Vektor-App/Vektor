import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vektor_app/src/ui/amount_field.dart';
import 'package:vektor_app/src/ui/theme.dart';
import 'package:vektor_core/vektor_core.dart';

import '../support/contrast.dart';
import '../support/palettes.dart';

/// The texts on each background, by role.
const _texts = {
  'bg': ['text', 'muted', 'accent', 'ok', 'bad', 'warn'],
  'surface': ['text', 'muted', 'accent', 'ok', 'bad', 'warn'],
  'accentSoft': ['text', 'muted', 'accent', 'bad'],
  'accent': ['onAccent'],
  'sun': ['onSun'],
  // A filled button on the sun.
  'onSun': ['sun'],
  'bad': ['onAccent'],
  'badSoft': ['text', 'muted', 'accent', 'bad'],
  'okSoft': ['text', 'ok'],
  'sunSoft': ['text', 'warn'],
  // Disabled.
  'line': ['muted'],
  'muted': ['surface'],
  // A message at the bottom.
  'text': ['surface'],
};

/// What is under the mouse or pressed: the text, the fill and the layer on it.
const _layers = [
  ('text', 'bg', 'accent'),
  ('text', 'surface', 'accent'),
  ('text', 'accentSoft', 'accent'),
  ('muted', 'bg', 'accent'),
  ('muted', 'surface', 'accent'),
  ('accent', 'bg', 'accent'),
  ('accent', 'surface', 'accent'),
  ('accent', 'accentSoft', 'accent'),
  ('accent', 'badSoft', 'accent'),
  ('onAccent', 'accent', 'onAccent'),
  ('onAccent', 'bad', 'onAccent'),
  ('bad', 'bg', 'bad'),
  ('bad', 'surface', 'bad'),
  ('bad', 'badSoft', 'bad'),
  ('bad', 'accentSoft', 'bad'),
  ('ok', 'okSoft', 'ok'),
  ('warn', 'sunSoft', 'warn'),
  ('onSun', 'sun', 'onSun'),
  ('sun', 'onSun', 'sun'),
];

/// Icons and the rings of the focus and of an error, on each background.
const _icons = {
  'bg': ['accent', 'muted', 'bad', 'warn'],
  'surface': ['accent', 'muted', 'bad', 'warn', 'ok'],
  'accentSoft': ['accent', 'muted'],
  'accent': ['surface'],
  'muted': ['surface'],
  'bad': ['surface'],
  'warn': ['surface'],
  'sun': ['onSun'],
};

/// Always light, with what is on the sun.
const _lightOnSun = ['bg', 'accentSoft', 'badSoft', 'okSoft', 'sunSoft'];

// S-34b, AC-209.
void main() {
  for (final (:name, :palette, mode: _, :theme) in paletteVariants) {
    final roles = rolesOf(theme);

    void expectContrast(
      Color color,
      Color background,
      double min,
      String reason,
    ) => expect(
      contrastOf(color, background),
      greaterThanOrEqualTo(min),
      reason: reason,
    );

    test('S-34b: texts can be read, $name', () {
      for (final MapEntry(key: background, value: texts) in _texts.entries) {
        for (final text in texts) {
          expectContrast(
            roles[text]!,
            roles[background]!,
            4.5,
            '$text on $background',
          );
        }
      }
    });

    test('S-34b: texts can be read in every state, $name', () {
      for (final (text, fill, layer) in _layers) {
        for (final opacity in [AppState.hover, AppState.press]) {
          expectContrast(
            roles[text]!,
            Color.alphaBlend(
              roles[layer]!.withValues(alpha: opacity),
              roles[fill]!,
            ),
            4.5,
            '$text on $fill with $opacity of $layer',
          );
        }
      }
    });

    testWidgets('S-34b: the zero of an empty amount can be read, $name', (
      tester,
    ) async {
      final controller = TextEditingController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: Scaffold(
            body: AmountField(
              label: 'Amount',
              controller: controller,
              currency: currencies['EUR']!,
              isLarge: true,
            ),
          ),
        ),
      );
      final field = tester.widget<TextField>(find.byType(TextField));
      final pale = field.decoration!.hintStyle!.color!;

      for (final background in ['bg', 'surface']) {
        expectContrast(
          Color.alphaBlend(pale, roles[background]!),
          roles[background]!,
          4.5,
          'the zero on $background',
        );
      }
    });

    test('S-34b: fields and blocks on the sun can be read, $name', () {
      final light = rolesOf(palette.light);

      for (final background in _lightOnSun) {
        expectContrast(
          roles['onSun']!,
          light[background]!,
          4.5,
          'onSun on the light $background',
        );
      }
    });

    test('S-34b: icons and rings are seen, $name', () {
      for (final MapEntry(key: background, value: icons) in _icons.entries) {
        for (final icon in icons) {
          expectContrast(
            roles[icon]!,
            roles[background]!,
            3,
            '$icon on $background',
          );
        }
      }
    });

    test('S-34b: a warning is not taken for another colour, $name', () {
      for (final other in ['bad', 'accent']) {
        expect(
          _distance(roles['warn']!, roles[other]!),
          greaterThan(0.15),
          reason: 'warn and $other',
        );
      }
    });
  }
}

/// From 0 to about 1.7.
double _distance(Color a, Color b) =>
    sqrt(pow(a.r - b.r, 2) + pow(a.g - b.g, 2) + pow(a.b - b.b, 2));
