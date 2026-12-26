import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/user_data.dart';
import '../app_card.dart';
import '../command_form.dart';
import '../theme.dart';

/// Offers to read the notifications of banks, as the last step of the setup on
/// Android (UC-2).
class NotificationsStep extends StatelessWidget {
  const NotificationsStep({
    required this.data,
    required this.header,
    required this.onConnect,
    super.key,
  });

  final UserData data;
  final Widget Function(bool isRunning) header;

  /// The setup ends there.
  final VoidCallback onConnect;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final ThemeData(:colorScheme, :textTheme) = Theme.of(context);

    return CommandForm(
      data: data,
      command: (id) => UpdateSettings(id, setupStep: SetupStep.done),
      header: header,
      label: texts.setupNotificationsSkip,
      runningLabel: texts.saving,
      mainAction: (
        label: texts.setupNotificationsConnect,
        onPressed: onConnect,
      ),
      builder: (_, _) => [
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpace.inline,
            children: [
              Text(texts.setupNotificationsText, style: textTheme.bodyLarge),

              Text(
                texts.setupNotificationsNote,
                style: textTheme.bodyMedium?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
