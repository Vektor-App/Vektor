import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vektor_app/l10n/app_localizations.dart';
import 'package:vektor_app/src/app_icon/app_icon.dart';
import 'package:vektor_app/src/ui/module_switch.dart';
import 'package:vektor_app/src/ui/palettes.dart';
import 'package:vektor_app/src/ui/settings/settings_screen.dart';

import '../../support/app_harness.dart';
import '../../support/broken_words.dart';
import '../../support/palettes.dart';

void main() {
  Future<void> openTheme(WidgetTester tester, AppHarness app) async {
    await app.tap(find.byIcon(Icons.more_horiz_rounded));
    await app.waitFor(find.text('Settings'));
    await app.tap(find.text('Settings'));
    await app.waitFor(find.text('Theme'));
    await app.tap(find.text('Theme'));
    await tester.pumpAndSettle();
  }

  Brightness brightness(WidgetTester tester) =>
      Theme.of(tester.element(find.byType(Scaffold).last)).brightness;

  testApp('a theme is used at once, without the server', (tester, app) async {
    await app.show();
    await app.signIn();
    await openTheme(tester, app);
    await app.goOffline();

    for (final (name, expected) in [
      ('Dark', Brightness.dark),
      ('Light', Brightness.light),
      ('Dark', Brightness.dark),
      ('Same as the system', Brightness.light),
    ]) {
      await app.tap(find.text(name));
      await tester.pumpAndSettle();
      expect(brightness(tester), expected, reason: name);
    }
    expect(app.server.requests, isNot(contains('POST /v1/commands')));

    // The row follows, also when the look is the same.
    await app.tap(find.text('Light'));
    await app.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.byType(SettingsScreen), findsOneWidget);
    expect(find.text('Warm road · Light'), findsOneWidget);
  });

  /// All the colours of the open screen are those of the variant.
  void expectLook(WidgetTester tester, ThemeData expected, {String? reason}) =>
      expect(
        rolesOf(Theme.of(tester.element(find.byType(Scaffold).last))),
        rolesOf(expected),
        reason: reason,
      );

  // S-34a, AC-208.
  testApp('S-34a: a palette is used at once, without the server', (
    tester,
    app,
  ) async {
    await app.show();
    await app.signIn();
    await openTheme(tester, app);
    await app.goOffline();
    expectLook(tester, AppPalette.warmRoad.light);

    for (final (name, palette) in [
      ('Sea', AppPalette.sea),
      ('Forest', AppPalette.forest),
      ('Graphite', AppPalette.graphite),
      ('Warm road', AppPalette.warmRoad),
      ('Sea', AppPalette.sea),
    ]) {
      await app.tap(find.text(name));
      await tester.pumpAndSettle();
      expectLook(tester, palette.light, reason: name);
      // The check mark is at the chosen one.
      expect(
        tester.getCenter(find.byIcon(Icons.check_rounded)).dy,
        moreOrLessEquals(tester.getCenter(find.text(name)).dy, epsilon: 1),
      );
    }

    // Neither changes the other.
    await app.tap(find.text('Dark'));
    await tester.pumpAndSettle();
    expectLook(tester, AppPalette.sea.dark);
    await app.tap(find.text('Forest'));
    await tester.pumpAndSettle();
    expectLook(tester, AppPalette.forest.dark);
    expect(app.server.requests, isNot(contains('POST /v1/commands')));
  });

  testApp('S-34a: the look stays after a sign-out and a restart', (
    tester,
    app,
  ) async {
    await app.show();
    await app.signIn();
    await openTheme(tester, app);
    await app.goOffline();
    await app.tap(find.text('Dark'));
    await app.tap(find.text('Sea'));

    await tester.runAsync(() => app.auth.signOut(confirmedUnsent: true));
    await app.waitFor(find.text('Server address'));
    expectLook(tester, AppPalette.sea.dark);

    await tester.pumpWidget(const SizedBox());
    app.restart();
    await app.show();
    expect(find.text('Server address'), findsOneWidget);
    expectLook(tester, AppPalette.sea.dark);
  });

  testApp('S-34a: the settings show the palette and the mode', (
    tester,
    app,
  ) async {
    await app.show();
    await app.signIn();
    await openTheme(tester, app);
    // The title of the screen and the two choices.
    expect(find.text('Theme'), findsOneWidget);
    expect(find.text('Mode'), findsOneWidget);
    expect(find.text('Palette'), findsOneWidget);

    await app.tap(find.text('Sea'));
    await app.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.text('Sea · Same as the system'), findsOneWidget);

    await app.tap(find.text('Theme'));
    await tester.pumpAndSettle();
    await app.tap(find.text('Dark'));
    await app.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.text('Sea · Dark'), findsOneWidget);
  });

  // AC-210.
  testApp('S-34d: the switch is under the palettes, with its warning', (
    tester,
    app,
  ) async {
    final icon = _Icon();
    app.appIcon = icon;
    await app.show();
    await app.signIn();
    await openTheme(tester, app);
    await app.goOffline();
    final title = find.text('Icon follows the theme');
    final warning = find.text(
      'The icon changes when you leave the app or lock the screen. The app '
      'closes then: what you have not saved is lost. Its shortcut on the home '
      'screen may disappear or move.',
    );
    bool isOn() => tester
        .widget<ModuleSwitch>(
          find.ancestor(of: title, matching: find.byType(ModuleSwitch)),
        )
        .value;
    await tester.ensureVisible(title);
    await tester.pumpAndSettle();
    expect(isOn(), isFalse);
    expect(warning, findsOneWidget);
    expect(
      tester.getTopLeft(title).dy,
      greaterThan(tester.getBottomLeft(find.text('Graphite')).dy),
    );

    // Without the switch the palette changes only the app.
    await app.tap(find.text('Sea'));
    expect(icon.shown, [AppPalette.warmRoad]);

    await app.tap(title);
    await tester.pumpAndSettle();
    expect(isOn(), isTrue);
    expect(warning, findsOneWidget);
    expect(icon.shown.last, AppPalette.sea);
    await app.tap(find.text('Forest'));
    expect(icon.shown.last, AppPalette.forest);
    await app.tap(find.text('Dark'));
    expect(icon.shown.last, AppPalette.forest);

    // The choice is still there after a restart.
    await tester.pumpWidget(const SizedBox());
    app.restart();
    await app.show();
    await openTheme(tester, app);
    expect(isOn(), isTrue);

    await app.tap(title);
    await tester.pumpAndSettle();
    expect(isOn(), isFalse);
    expect(icon.shown.last, AppPalette.warmRoad);
    expectLook(tester, AppPalette.forest.dark);
  });

  testApp('S-34d: no switch where the icon cannot change', (tester, app) async {
    await app.show();
    await app.signIn();
    await openTheme(tester, app);

    expect(find.text('Graphite'), findsOneWidget);
    expect(
      find.text('Icon follows the theme', skipOffstage: false),
      findsNothing,
    );
  });

  testApp('the theme follows the system until one is chosen', (
    tester,
    app,
  ) async {
    await app.show();
    expect(brightness(tester), Brightness.light);

    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    await tester.pumpAndSettle();
    expect(brightness(tester), Brightness.dark);

    tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
    await tester.pumpAndSettle();
    await app.signIn();
    await openTheme(tester, app);
    await app.tap(find.text('Light'));
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    await tester.pumpAndSettle();
    expect(brightness(tester), Brightness.light);
  });

  // The last ones: the real letters stay for the whole file.
  for (final Locale(:languageCode) in AppLocalizations.supportedLocales) {
    testApp('S-34a: a long look goes on in the next line, $languageCode', (
      tester,
      app,
    ) async {
      await loadNunito(tester);
      final texts = lookupAppLocalizations(Locale(languageCode));
      await app.show(
        locale: Locale(languageCode),
        size: const Size(320, 568),
        textScale: 2,
      );
      await app.signIn();
      await app.tap(find.byIcon(Icons.more_horiz_rounded));
      await app.tap(find.text(texts.settings));
      final look = find.text('${texts.paletteWarmRoad} · ${texts.themeSystem}');
      await app.waitFor(look);

      // Not smaller than the title, and nothing is cut.
      expect(
        tester.getSize(look).height,
        greaterThanOrEqualTo(2 * tester.getSize(find.text(texts.theme)).height),
      );
      expect(tester.getRect(look).right, lessThan(320));
      expect(brokenWords(tester), isEmpty);
      expect(tester.takeException(), isNull);
    });

    // AC-210.
    testApp('large letters break no word of the theme, $languageCode', (
      tester,
      app,
    ) async {
      await loadNunito(tester);
      final texts = lookupAppLocalizations(Locale(languageCode));
      app.appIcon = _Icon();
      await app.show(
        locale: Locale(languageCode),
        size: const Size(320, 568),
        textScale: 2,
      );
      await app.signIn();
      await app.tap(find.byIcon(Icons.more_horiz_rounded));
      await app.tap(find.text(texts.settings));
      await app.waitFor(find.text(texts.theme));
      await app.tap(find.text(texts.theme));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text(texts.iconFollowsThemeAndroid));
      await tester.pumpAndSettle();

      expect(brokenWords(tester), isEmpty);
      expect(tester.takeException(), isNull);
    });
  }
}

class _Icon implements AppIcon {
  final shown = <AppPalette>[];

  @override
  Future<void> show(AppPalette palette) async => shown.add(palette);
}
