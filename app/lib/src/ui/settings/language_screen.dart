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
class LanguageScreen extends StatelessWidget {
  const LanguageScreen({required this.data, required this.language, super.key});

  final UserData data;

  /// The saved one.
  final Language language;

  @override
  Widget build(BuildContext context) => StreamBuilder(
    stream: data.settings,
    builder: (context, snapshot) {
      final saved = snapshot.data?.language ?? language;

      // Another saved one, also from another device, settles the last try.
      return _LanguageForm(key: ValueKey(saved), data: data, saved: saved);
    },
  );
}

class _LanguageForm extends StatefulWidget {
  const _LanguageForm({required this.data, required this.saved, super.key});

  final UserData data;
  final Language saved;

  @override
  State<_LanguageForm> createState() => _LanguageFormState();
}

class _LanguageFormState extends State<_LanguageForm> {
  /// The last one that was tapped.
  late var _chosen = widget.saved;

  /// The [_chosen] one is shown only now.
  var _isSaving = false;

  /// Of the form. Another one forgets the last try.
  var _tries = UniqueKey();

  void _setSaving(bool isSaving) {
    if (mounted) setState(() => _isSaving = isSaving);
  }

  @override
  Widget build(BuildContext context) {
    final language = _isSaving ? _chosen : widget.saved;

    return InLanguage(
      language: language,
      builder: (context) {
        final texts = AppLocalizations.of(context);

        return CommandForm(
          key: _tries,
          data: widget.data,
          command: (id) => UpdateSettings(id, language: _chosen),
          header: (_) => BackHeader(title: texts.language),
          label: null,
          runningLabel: texts.saving,
          onSubmit: () => _setSaving(true),
          onDone: () => _setSaving(false),
          onFailed: () => _setSaving(false),
          builder: (_, submit) => [
            AppCard(
              child: LanguageField(
                value: language,
                onChanged: (next) {
                  if (next == language) {
                    setState(() => _tries = UniqueKey());
                    return;
                  }

                  _chosen = next;
                  submit();
                },
              ),
            ),
          ],
        );
      },
    );
  }
}
