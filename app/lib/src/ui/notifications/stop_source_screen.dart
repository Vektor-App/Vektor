import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/template_row.dart';
import '../../local/user_data.dart';
import '../app_card.dart';
import '../command_form.dart';
import '../done_message.dart';
import '../screen_layout.dart';

/// Asks before an app is not read any more on this device. Closes with true when
/// it is not.
class StopSourceScreen extends StatelessWidget {
  const StopSourceScreen({required this.data, required this.source, super.key});

  final UserData data;
  final NotificationSource source;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);

    return CommandForm(
      data: data,
      command: (id) => DeleteNotificationSource(id, package: source.package),
      header: (_) =>
          BackHeader(title: texts.sourceStopTitle, subtitle: source.appLabel),
      label: texts.sourceStopAction,
      runningLabel: texts.saving,
      isDestructive: true,
      onDone: () => closeWith(context, texts.sourceStopped, true),
      secondary: ({required mayBeApplied}) => TextButton(
        onPressed: mayBeApplied ? null : () => Navigator.of(context).pop(),
        child: Text(texts.endDeviceKeep),
      ),
      builder: (_, _) => [AppCard(child: Text(texts.sourceStopText))],
    );
  }
}
