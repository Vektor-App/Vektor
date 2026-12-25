import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../app_card.dart';
import '../choice_screen.dart';
import '../command_form.dart';
import '../screen_layout.dart';
import '../theme.dart';
import 'assign_parts.dart';
import 'assign_subject.dart';

/// One of the events or of the payments.
typedef WhichOption = ({
  Assignment assignment,
  String name,
  String note,

  /// What it does, shown when it is chosen.
  Widget effect,
});

/// Which event or which payment the transaction was for. Closes with the
/// [Assignment] that is saved (UC-14).
class WhichScreen extends StatefulWidget {
  const WhichScreen({
    required this.subject,
    required this.title,
    required this.subtitle,
    required this.options,
    required this.selected,
    super.key,
  });

  final AssignSubject subject;
  final String title;
  final String subtitle;
  final List<WhichOption> options;

  /// Its number in [options]. Null: the user chooses.
  final int? selected;

  @override
  State<WhichScreen> createState() => _WhichScreenState();
}

class _WhichScreenState extends State<WhichScreen> {
  late var _selected = widget.selected;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final WhichScreen(:subject, :title, :subtitle, :options) = widget;
    final selected = _selected;
    final option = selected == null ? null : options[selected];

    return CommandForm(
      data: subject.data,
      command: option == null
          ? null
          : (id) => subject.command(id, option.assignment),
      missing: option == null ? texts.assignMissing : null,
      header: (_) => BackHeader(title: title, subtitle: subtitle),
      label: texts.save,
      runningLabel: texts.saving,
      finalRefusal: (error) => assignRefusal(texts, error, subject),
      onDone: () => Navigator.of(context).pop(option!.assignment),
      builder: (_, _) => [
        SubjectBlock(subject: subject),
        AppCard(
          hasRows: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpace.inline,
            children: [
              for (final (index, option) in options.indexed)
                ChoiceOption(
                  label: option.name,
                  note: option.note,
                  isSelected: index == selected,
                  onTap: () => setState(() => _selected = index),
                ),
            ],
          ),
        ),
        ?option?.effect,
      ],
    );
  }
}
