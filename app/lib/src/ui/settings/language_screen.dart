import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/user_data.dart';
import '../app_card.dart';
import '../command_form.dart';
import '../in_language.dart';
import '../screen_layout.dart';
import 'language_field.dart';

/// A tap changes the language at once and saves it.
class LanguageScreen extends StatefulWidget {
  const LanguageScreen({required this.data, required this.language, super.key});

  final UserData data;

  /// The saved one.
  final Language language;

  @override
  State<LanguageScreen> createState() => _LanguageScreenState();
}

class _LanguageScreenState extends State<LanguageScreen> {
  /// The last one that was tapped.
  late var _chosen = widget.language;

  /// It could not be saved, or it is not known whether it was: the saved one is
  /// shown.
  var _isFailed = false;

  void _handleFailed() {
    if (mounted) setState(() => _isFailed = true);
  }

  @override
  Widget build(BuildContext context) => StreamBuilder(
    stream: widget.data.settings,
    builder: (context, snapshot) {
      final saved = snapshot.data?.language ?? widget.language;
      final language = _isFailed ? saved : _chosen;

      return InLanguage(
        language: language,
        builder: (context) {
          final texts = AppLocalizations.of(context);

          return CommandForm(
            data: widget.data,
            command: (id) => UpdateSettings(id, language: _chosen),
            header: (_) => BackHeader(title: texts.language),
            label: null,
            runningLabel: texts.saving,
            onSubmit: () => setState(() => _isFailed = false),
            onDone: () {},
            onFailed: _handleFailed,
            builder: (_, submit) => [
              AppCard(
                child: LanguageField(
                  value: language,
                  onChanged: (next) {
                    if (next == language) return;

                    _chosen = next;
                    submit();
                  },
                ),
              ),
            ],
          );
        },
      );
    },
  );
}
