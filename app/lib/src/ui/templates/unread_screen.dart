import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../app_card.dart';
import '../screen_layout.dart';
import '../theme.dart';
import '../tone.dart';
import '../warning_block.dart';

/// Asks before a template is saved that does not read some of its [samples].
/// Closes with true to save it.
class UnreadScreen extends StatelessWidget {
  const UnreadScreen({required this.samples, super.key});

  final List<String> samples;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);

    return ScreenLayout(
      header: BackHeader(title: texts.templateSaveTitle),
      actions: [
        MainButton(
          label: texts.templateCorrect,
          onPressed: () => Navigator.of(context).pop(false),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(texts.templateSaveAnyway),
        ),
      ],
      children: [
        WarningBlock(
          tone: Tone.warn,
          title: texts.templateUnread(samples.length),
          text: texts.templateUnreadText,
        ),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpace.betweenCards,
            children: [for (final sample in samples) Text(sample)],
          ),
        ),
      ],
    );
  }
}
