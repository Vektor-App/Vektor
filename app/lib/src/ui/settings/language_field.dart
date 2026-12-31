import 'package:material_ui/material_ui.dart' hide Chip;
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../chip.dart';
import '../chip_field.dart';

class LanguageField extends StatelessWidget {
  const LanguageField({
    required this.value,
    required this.onChanged,
    super.key,
  });

  final Language value;
  final ValueChanged<Language> onChanged;

  @override
  Widget build(BuildContext context) => ChipField(
    label: AppLocalizations.of(context).language,
    chips: [
      for (final language in const [Language.en, Language.ru, Language.uk])
        Chip(
          label: languageName(language),
          isSelected: language == value,
          onTap: () => onChanged(language),
        ),
    ],
  );
}

/// The same in every language of the app.
String languageName(Language language) => switch (language) {
  Language.en => 'English',
  Language.ru => 'Русский',
  Language.uk => 'Українська',
};
