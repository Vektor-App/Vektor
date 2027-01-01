import 'package:material_ui/material_ui.dart';

/// `docs/ui/tokens.json`; the test compares every value with it.
abstract final class AppRadius {
  static const sunBlock = Radius.circular(32);
  static const card = Radius.circular(28);
  static const inner = Radius.circular(20);
  static const button = Radius.circular(28);
  static const chip = Radius.circular(22);
}

abstract final class AppSpace {
  static const screenEdge = 12.0;
  static const cardPadding = 16.0;
  static const betweenCards = 8.0;
  static const betweenFields = 12.0;
  static const inline = 8.0;

  /// Not a token: the sides of a row or a button in a card, in the highlight.
  static const rowPadding = 12.0;
}

abstract final class AppSize {
  static const touchTarget = 44.0;
  static const mainButton = 56.0;
}

/// The opacity of the layer in the colour of the content.
abstract final class AppState {
  static const hover = 0.08;
  static const press = 0.12;
}

/// The roles that Material does not have.
class AppColors extends ThemeExtension<AppColors> {
  const AppColors({
    required this.sun,
    required this.sunDeep,
    required this.sunSoft,
    required this.onSun,
    required this.rail,
    required this.ok,
    required this.okSoft,
    required this.warn,
  });

  static AppColors of(BuildContext context) =>
      Theme.of(context).extension<AppColors>()!;

  final Color sun;
  final Color sunDeep;

  /// Also the soft pair of [warn].
  final Color sunSoft;
  final Color onSun;
  final Color rail;
  final Color ok;
  final Color okSoft;
  final Color warn;

  // Always replaced as a whole, by another theme.
  @override
  AppColors copyWith() => this;

  @override
  AppColors lerp(AppColors? other, double t) => other == null
      ? this
      : AppColors(
          sun: Color.lerp(sun, other.sun, t)!,
          sunDeep: Color.lerp(sunDeep, other.sunDeep, t)!,
          sunSoft: Color.lerp(sunSoft, other.sunSoft, t)!,
          onSun: Color.lerp(onSun, other.onSun, t)!,
          rail: Color.lerp(rail, other.rail, t)!,
          ok: Color.lerp(ok, other.ok, t)!,
          okSoft: Color.lerp(okSoft, other.okSoft, t)!,
          warn: Color.lerp(warn, other.warn, t)!,
        );
}

final lightTheme = _theme(
  background: const Color(0xFFFBECE6),
  scheme: const ColorScheme(
    brightness: Brightness.light,
    primary: Color(0xFF6D2460),
    onPrimary: Color(0xFFFFFFFF),
    primaryContainer: Color(0xFFF6DDEA),
    onPrimaryContainer: Color(0xFF6D2460),
    secondary: Color(0xFF6D2460),
    onSecondary: Color(0xFFFFFFFF),
    secondaryContainer: Color(0xFFF6DDEA),
    onSecondaryContainer: Color(0xFF6D2460),
    surface: Color(0xFFFFFFFF),
    onSurface: Color(0xFF3A1A35),
    onSurfaceVariant: Color(0xFF74546C),
    outline: Color(0xFFEED6CD),
    outlineVariant: Color(0xFFEED6CD),
    error: Color(0xFFB02318),
    onError: Color(0xFFFFFFFF),
    errorContainer: Color(0xFFFFE0DA),
    onErrorContainer: Color(0xFFB02318),
  ),
  colors: const AppColors(
    sun: Color(0xFFFFC95C),
    sunDeep: Color(0xFFE79A17),
    sunSoft: Color(0xFFFFF0CF),
    onSun: Color(0xFF3A1A35),
    rail: Color(0xFFE3BFB3),
    ok: Color(0xFF1F6A45),
    okSoft: Color(0xFFDDF0E2),
    warn: Color(0xFF8A4300),
  ),
);

final darkTheme = _theme(
  background: const Color(0xFF1C111E),
  scheme: const ColorScheme(
    brightness: Brightness.dark,
    primary: Color(0xFFF2B5E1),
    onPrimary: Color(0xFF2C1029),
    primaryContainer: Color(0xFF4A2B47),
    onPrimaryContainer: Color(0xFFF2B5E1),
    secondary: Color(0xFFF2B5E1),
    onSecondary: Color(0xFF2C1029),
    secondaryContainer: Color(0xFF4A2B47),
    onSecondaryContainer: Color(0xFFF2B5E1),
    surface: Color(0xFF2B1C2E),
    onSurface: Color(0xFFFBEFF3),
    onSurfaceVariant: Color(0xFFC3A9BF),
    outline: Color(0xFF47324A),
    outlineVariant: Color(0xFF47324A),
    error: Color(0xFFFFA195),
    onError: Color(0xFF2C1029),
    errorContainer: Color(0xFF4E2529),
    onErrorContainer: Color(0xFFFFA195),
  ),
  colors: const AppColors(
    sun: Color(0xFFF5BC4B),
    sunDeep: Color(0xFFE79A17),
    sunSoft: Color(0xFF48351C),
    onSun: Color(0xFF3A1A35),
    rail: Color(0xFF644767),
    ok: Color(0xFF86D9A9),
    okSoft: Color(0xFF1F3F2F),
    warn: Color(0xFFFFCB7D),
  ),
);

/// All figures of Nunito have one width, so columns of numbers line up.
final _textTheme = TextTheme(
  // The main number.
  displayLarge: _style(60, _bold, 1.1),
  // The number of a block.
  displayMedium: _style(44, _bold, 1.1),
  // The title of a screen.
  headlineMedium: _style(28, _bold),
  // A section.
  titleLarge: _style(22, _bold),
  // The title of a card.
  titleMedium: _style(18, _bold),
  bodyLarge: _style(16, _semibold),
  bodyMedium: _style(15, _medium),
  // Secondary text.
  bodySmall: _style(14, _medium),
  // Buttons.
  labelLarge: _style(16, _bold),
  // Labels of a chart.
  labelSmall: _style(13, _medium),
);

// Without the letter spacing of Material.
TextStyle _style(double size, FontWeight weight, [double height = 1.4]) =>
    TextStyle(
      fontSize: size,
      fontWeight: weight,
      height: height,
      letterSpacing: 0,
    );

const _medium = FontWeight.w500;
const _semibold = FontWeight.w600;
const _bold = FontWeight.w700;

/// Every control in every state: `docs/ui.md`, "States". The [layer] of hover and
/// press has the colour of the [content] by default. One with a [fill] has the
/// ring of the focus outside, unless [isRingInside]. A [isChosen] one of several
/// still differs from the others when it is disabled.
ButtonStyle controlStyle(
  ColorScheme scheme, {
  required Color content,
  Color? layer,
  Color fill = Colors.transparent,
  bool isRingInside = false,
  bool isChosen = false,
}) {
  final isFilled = fill.a > 0;
  final disabledFill = isChosen ? scheme.onSurfaceVariant : scheme.outline;

  return ButtonStyle(
    elevation: const WidgetStatePropertyAll(0),
    // It would lie on the one of the fill.
    overlayColor: const WidgetStatePropertyAll(Colors.transparent),
    foregroundColor: WidgetStateProperty.resolveWith(
      (states) => states.contains(WidgetState.disabled)
          ? (isChosen ? scheme.surface : scheme.onSurfaceVariant)
          : content,
    ),
    backgroundColor: WidgetStateProperty.resolveWith(
      (states) => states.contains(WidgetState.disabled)
          ? (isFilled ? disabledFill : Colors.transparent)
          : _withLayer(states, layer ?? content, fill),
    ),
    side: _ring(scheme, isInside: isRingInside || !isFilled),
  );
}

/// A field that opens a list looks like a field to type in.
ButtonStyle fieldStyle(ThemeData theme, {required bool hasError}) {
  final ThemeData(colorScheme: scheme, scaffoldBackgroundColor: fill) = theme;

  return controlStyle(scheme, content: scheme.onSurface, fill: fill).copyWith(
    backgroundColor: WidgetStateProperty.resolveWith((states) {
      if (states.contains(WidgetState.disabled)) return scheme.outline;
      if (states.contains(WidgetState.pressed)) {
        return _withLayer(states, scheme.primary, scheme.primaryContainer);
      }

      return states.contains(WidgetState.hovered)
          ? scheme.primaryContainer
          : fill;
    }),
    side: _ring(
      scheme,
      isInside: true,
      other: hasError
          ? BorderSide(color: scheme.error, width: 2)
          : BorderSide.none,
    ),
  );
}

/// One layer at a time: two would leave too little contrast.
Color _withLayer(Set<WidgetState> states, Color layer, Color fill) {
  final opacity = states.contains(WidgetState.pressed)
      ? AppState.press
      : states.contains(WidgetState.hovered)
      ? AppState.hover
      : 0.0;

  return Color.alphaBlend(layer.withValues(alpha: opacity), fill);
}

WidgetStateBorderSide _ring(
  ColorScheme scheme, {
  required bool isInside,
  BorderSide other = BorderSide.none,
}) => WidgetStateBorderSide.resolveWith(
  (states) => states.contains(WidgetState.focused)
      ? BorderSide(
          color: scheme.primary,
          width: 2,
          // Outside with a gap of 2: on the fill it would not be seen.
          strokeAlign: isInside ? BorderSide.strokeAlignInside : 3,
        )
      : other,
);

ThemeData _theme({
  required Color background,
  required ColorScheme scheme,
  required AppColors colors,
}) {
  final text = _textTheme.apply(
    fontFamily: 'Nunito',
    bodyColor: scheme.onSurface,
    displayColor: scheme.onSurface,
  );
  const buttonShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.all(AppRadius.button),
  );
  OutlineInputBorder border([BorderSide side = BorderSide.none]) =>
      OutlineInputBorder(
        borderRadius: const BorderRadius.all(AppRadius.inner),
        borderSide: side,
        gapPadding: 0,
      );

  return ThemeData(
    colorScheme: scheme,
    scaffoldBackgroundColor: background,
    fontFamily: 'Nunito',
    textTheme: text,
    iconTheme: IconThemeData(color: scheme.onSurface),
    // The smaller controls of a desktop would be under 44.
    visualDensity: VisualDensity.standard,
    materialTapTargetSize: MaterialTapTargetSize.padded,
    extensions: [colors],
    splashFactory: NoSplash.splashFactory,
    filledButtonTheme: FilledButtonThemeData(
      style:
          controlStyle(
            scheme,
            content: scheme.onPrimary,
            fill: scheme.primary,
          ).merge(
            FilledButton.styleFrom(
              minimumSize: const Size.square(AppSize.mainButton),
              shape: buttonShape,
            ),
          ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: controlStyle(scheme, content: scheme.primary).merge(
        TextButton.styleFrom(
          minimumSize: const Size.square(AppSize.touchTarget),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpace.rowPadding,
            vertical: AppSpace.inline,
          ),
          shape: buttonShape,
        ),
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style:
          controlStyle(
            scheme,
            content: scheme.onSurface,
            layer: scheme.primary,
          ).copyWith(
            minimumSize: const WidgetStatePropertyAll(
              Size.square(AppSize.touchTarget),
            ),
          ),
    ),
    inputDecorationTheme: InputDecorationThemeData(
      filled: true,
      fillColor: WidgetStateColor.resolveWith(
        (states) =>
            states.contains(WidgetState.disabled) ? scheme.outline : background,
      ),
      hoverColor: scheme.primaryContainer,
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      border: border(),
      enabledBorder: border(),
      disabledBorder: border(),
      focusedBorder: border(BorderSide(color: scheme.primary, width: 2)),
      errorBorder: border(BorderSide(color: scheme.error, width: 2)),
      focusedErrorBorder: border(BorderSide(color: scheme.primary, width: 2)),
    ),
  );
}
