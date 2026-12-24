import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/user_data.dart';
import '../app_card.dart';
import '../command_form.dart';
import '../in_language.dart';
import '../screen_layout.dart';
import 'language_field.dart';

class LanguageScreen extends StatefulWidget {
  const LanguageScreen({required this.data, required this.language, super.key});

  final UserData data;
  final Language language;

  @override
  State<LanguageScreen> createState() => _LanguageScreenState();
}

class _LanguageScreenState extends State<LanguageScreen> {
  late var _language = widget.language;

  @override
  Widget build(BuildContext context) => InLanguage(
    language: _language,
    builder: (context) {
      final texts = AppLocalizations.of(context);

      return CommandForm(
        data: widget.data,
        command: (id) => UpdateSettings(id, language: _language),
        header: (_) => BackHeader(title: texts.language),
        label: texts.save,
        runningLabel: texts.saving,
        builder: (_, _) => [
          AppCard(
            child: LanguageField(
              value: _language,
              onChanged: (language) => setState(() => _language = language),
            ),
          ),
        ],
      );
    },
  );
}
