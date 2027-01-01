import 'dart:convert';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:test/test.dart';
import 'package:vektor_app/src/ui/palettes.dart';
import 'package:vektor_app/src/ui/theme.dart';

import '../support/palettes.dart';

/// The theme repeats `docs/ui/tokens.json`: every value of it is here.
void main() {
  final tokens = jsonDecode(
    File('../docs/ui/tokens.json').readAsStringSync(),
  ) as Map<String, Object?>;

  Map<String, Object?> group(List<String> path) =>
      path.fold(tokens, (group, name) => group[name]! as Map<String, Object?>);

  Map<String, num> dimensions(List<String> path) => {
    for (final MapEntry(:key, :value) in group(path).entries)
      if (value case {r'$value': {'value': final num size}}) key: size,
  };

  // S-34b, AC-209.
  for (final (:name, :palette, :mode, :theme) in paletteVariants) {
    test('S-34b: colours, $name', () {
      String hex(Color color) =>
          '#${color.toARGB32().toRadixString(16).substring(2).toUpperCase()}';

      expect(
        {
          for (final MapEntry(:key, :value) in rolesOf(theme).entries)
            key: hex(value),
        },
        {
          for (final MapEntry(:key, :value) in group([
            'color',
            palette.name,
            mode,
          ]).entries)
            key: (value! as Map<String, Object?>)[r'$value'],
        },
      );
      expect(theme.brightness.name, mode);
    });

    test('type, $name', () {
      final text = theme.textTheme;

      expect({
        'mainNumber': text.displayLarge!.fontSize,
        'blockNumber': text.displayMedium!.fontSize,
        'screenTitle': text.headlineMedium!.fontSize,
        'section': text.titleLarge!.fontSize,
        'cardTitle': text.titleMedium!.fontSize,
        'bodyLarge': text.bodyLarge!.fontSize,
        'body': text.bodyMedium!.fontSize,
        'secondary': text.bodySmall!.fontSize,
        'chartLabel': text.labelSmall!.fontSize,
      }, dimensions(['font', 'size']));
      expect(text.bodyMedium!.fontFamily, 'Nunito');
    });
  }

  test('S-34b: the palettes of the tokens are those of the app', () {
    expect(group(['color']).keys, [
      for (final palette in AppPalette.values) palette.name,
    ]);
  });

  test('radii, spacing and sizes', () {
    expect({
      'sunBlock': AppRadius.sunBlock.x,
      'card': AppRadius.card.x,
      'inner': AppRadius.inner.x,
      'button': AppRadius.button.x,
      'chip': AppRadius.chip.x,
    }, dimensions(['radius']));
    expect({
      'screenEdge': AppSpace.screenEdge,
      'cardPadding': AppSpace.cardPadding,
      'betweenCards': AppSpace.betweenCards,
      'betweenFields': AppSpace.betweenFields,
      'inline': AppSpace.inline,
    }, dimensions(['space']));
    expect(
      {'hover': AppState.hover, 'press': AppState.press},
      {
        for (final MapEntry(:key, :value) in group(['state']).entries)
          key: (value! as Map<String, Object?>)[r'$value'],
      },
    );
    expect({
      'touchTarget': AppSize.touchTarget,
      'mainButton': AppSize.mainButton,
    }, dimensions(['size']));
  });
}
