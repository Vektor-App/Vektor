import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../app_card.dart';
import '../screen_layout.dart';
import '../tone.dart';
import '../warning_block.dart';

/// Asks before a refused record is discarded: this device has the only copy.
/// Closes with true to discard it.
class DiscardRecordScreen extends StatelessWidget {
  const DiscardRecordScreen({required this.record, super.key});

  /// What is in it. Null: not known.
  final String? record;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final record = this.record;

    return ScreenLayout(
      header: BackHeader(title: texts.feedDiscardTitle),
      actions: [
        MainButton(
          label: texts.feedDiscard,
          onPressed: () => Navigator.of(context).pop(true),
          isDestructive: true,
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(texts.feedDiscardKeep),
        ),
      ],
      children: [
        if (record != null) AppCard(child: Text(record)),
        WarningBlock(
          tone: Tone.warn,
          title: texts.feedDiscardWarning,
          text: texts.feedDiscardWarningText,
        ),
      ],
    );
  }
}
