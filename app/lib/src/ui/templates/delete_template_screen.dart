import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/user_data.dart';
import '../app_card.dart';
import '../command_form.dart';
import '../done_message.dart';
import '../screen_layout.dart';

/// Asks before a template is deleted. Closes with true when it is.
class DeleteTemplateScreen extends StatelessWidget {
  const DeleteTemplateScreen({
    required this.data,
    required this.id,
    required this.name,
    this.text,
    super.key,
  });

  final UserData data;
  final String id;

  /// Of its app, or of the template.
  final String name;

  /// What it means. Null: for a template of notifications.
  final String? text;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);

    return CommandForm(
      data: data,
      command: (commandId) => DeleteTemplate(commandId, templateId: id),
      header: (_) =>
          BackHeader(title: texts.templateDeleteTitle, subtitle: name),
      label: texts.deleteAction,
      runningLabel: texts.deleteRunning,
      isDestructive: true,
      onDone: () => closeWith(context, texts.templateDeleted, true),
      secondary: ({required mayBeApplied}) => TextButton(
        onPressed: mayBeApplied ? null : () => Navigator.of(context).pop(),
        child: Text(texts.endDeviceKeep),
      ),
      builder: (_, _) => [
        AppCard(child: Text(text ?? texts.templateDeleteText)),
      ],
    );
  }
}
