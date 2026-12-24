import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

/// A form in the [language] that is chosen on it, before it is saved. When the
/// form is left, the app is in the language of the account again.
class InLanguage extends StatelessWidget {
  const InLanguage({required this.language, required this.builder, super.key});

  final Language language;
  final WidgetBuilder builder;

  @override
  Widget build(BuildContext context) => Localizations.override(
    context: context,
    locale: Locale(language.name),
    child: Builder(builder: builder),
  );
}

/// Opens [screen] in the language of [context], which can be one of
/// [InLanguage].
Future<T?> openInLanguage<T>(BuildContext context, Widget screen) {
  final locale = Localizations.localeOf(context);

  return Navigator.of(context).push(
    MaterialPageRoute<T>(
      builder: (context) => Localizations.override(
        context: context,
        locale: locale,
        child: screen,
      ),
    ),
  );
}
