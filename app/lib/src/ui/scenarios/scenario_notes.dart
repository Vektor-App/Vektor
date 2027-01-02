import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../tone.dart';
import '../warning_block.dart';

/// Changes that are not applicable, the plan does not have what they are about.
class IgnoredNote extends StatelessWidget {
  const IgnoredNote({required this.count, super.key});

  final int count;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);

    return WarningBlock(
      tone: Tone.warn,
      title: texts.scenarioIgnored(count),
      text: texts.scenarioIgnoredText(count),
    );
  }
}

/// Instead of saving or applying what another device has deleted.
class ScenarioGone extends StatelessWidget {
  const ScenarioGone({super.key});

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);

    return Semantics(
      liveRegion: true,
      child: WarningBlock(
        tone: Tone.bad,
        title: texts.scenarioGone,
        text: texts.scenarioGoneText,
      ),
    );
  }
}
