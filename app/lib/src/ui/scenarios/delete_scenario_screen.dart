import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/scenario.dart';
import '../../local/user_data.dart';
import '../command_form.dart';
import '../done_message.dart';
import '../screen_layout.dart';
import '../tone.dart';
import '../warning_block.dart';

/// Asks before a scenario is deleted. Closes with true when it is.
class DeleteScenarioScreen extends StatelessWidget {
  const DeleteScenarioScreen({
    required this.data,
    required this.scenario,
    super.key,
  });

  final UserData data;
  final Scenario scenario;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);

    return CommandForm(
      data: data,
      command: (id) => DeleteScenario(id, scenarioId: scenario.id),
      header: (_) =>
          BackHeader(title: texts.scenarioDeleteTitle, subtitle: scenario.name),
      label: texts.deleteAction,
      runningLabel: texts.deleteRunning,
      isDestructive: true,
      onDone: () => closeWith(context, texts.scenarioDeleted, true),
      secondary: ({required mayBeApplied}) => TextButton(
        onPressed: mayBeApplied ? null : () => Navigator.of(context).pop(),
        child: Text(texts.endDeviceKeep),
      ),
      builder: (_, _) => [
        WarningBlock(tone: Tone.info, title: texts.scenarioDeleteText),
      ],
    );
  }
}
