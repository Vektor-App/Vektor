import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../app_card.dart';
import '../choice_screen.dart';
import '../screen_layout.dart';

/// Asks what a new template is for (UC-17).
class TemplateKindScreen extends StatefulWidget {
  const TemplateKindScreen({
    required this.onNotifications,
    required this.onStatements,
    super.key,
  });

  final VoidCallback onNotifications;
  final VoidCallback onStatements;

  @override
  State<TemplateKindScreen> createState() => _TemplateKindScreenState();
}

class _TemplateKindScreenState extends State<TemplateKindScreen> {
  var _isForStatements = false;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);

    return ScreenLayout(
      header: BackHeader(title: texts.templateNew),
      actions: [
        MainButton(
          label: texts.continueAction,
          onPressed: _isForStatements
              ? widget.onStatements
              : widget.onNotifications,
        ),
      ],
      children: [
        AppCard(
          hasRows: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (isForStatements, label, note) in [
                (
                  false,
                  texts.templateForNotifications,
                  texts.templateForNotificationsText,
                ),
                (
                  true,
                  texts.templateForStatements,
                  texts.templateForStatementsText,
                ),
              ])
                ChoiceOption(
                  label: label,
                  note: note,
                  isSelected: isForStatements == _isForStatements,
                  onTap: () =>
                      setState(() => _isForStatements = isForStatements),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
