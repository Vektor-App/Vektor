import 'dart:convert';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:test/test.dart';
import 'package:vektor_app/src/ui/theme.dart';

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

  for (final (name, theme) in [('light', lightTheme), ('dark', darkTheme)]) {
    test('colours, $name', () {
      final scheme = theme.colorScheme;
      final colors = theme.extension<AppColors>()!;
      String hex(Color color) =>
          '#${color.toARGB32().toRadixString(16).substring(2).toUpperCase()}';

      expect(
        {
          'bg': hex(theme.scaffoldBackgroundColor),
          'surface': hex(scheme.surface),
          'line': hex(scheme.outline),
          'text': hex(scheme.onSurface),
          'muted': hex(scheme.onSurfaceVariant),
          'accent': hex(scheme.primary),
          'onAccent': hex(scheme.onPrimary),
          'accentSoft': hex(scheme.primaryContainer),
          'bad': hex(scheme.error),
          'badSoft': hex(scheme.errorContainer),
          'sun': hex(colors.sun),
          'sunDeep': hex(colors.sunDeep),
          'sunSoft': hex(colors.sunSoft),
          'onSun': hex(colors.onSun),
          'rail': hex(colors.rail),
          'ok': hex(colors.ok),
          'okSoft': hex(colors.okSoft),
          'warn': hex(colors.warn),
        },
        {
          for (final MapEntry(:key, :value) in group(['color', name]).entries)
            key: (value! as Map<String, Object?>)[r'$value'],
        },
      );
      expect(theme.brightness.name, name);
    });

    test('amounts have contrast in small letters too, $name', () {
      final scheme = theme.colorScheme;
      final colors = theme.extension<AppColors>()!;

      for (final (color, background) in [
        (scheme.onSurface, scheme.surface),
        (scheme.onSurfaceVariant, scheme.surface),
        (colors.ok, scheme.surface),
        (colors.onSun, colors.sun),
        (scheme.error, scheme.errorContainer),
        (scheme.onSurface, scheme.errorContainer),
      ]) {
        final [darker, lighter] = [
          color.computeLuminance(),
          background.computeLuminance(),
        ]..sort();

        // WCAG 2.
        expect(
          (lighter + 0.05) / (darker + 0.05),
          greaterThanOrEqualTo(4.5),
          reason: '$color on $background',
        );
      }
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
