import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/review_item.dart';
import '../../local/user_data.dart';
import '../../parse/bank_reading.dart';
import '../../parse/bank_text.dart';
import '../../parse/bank_words.dart';
import '../app_card.dart';
import '../command_form.dart';
import '../screen_layout.dart';
import '../theme.dart';
import '../tone.dart';
import '../warning_block.dart';

/// Asks before an unrecognized notification is dismissed. Closes with true when
/// it is.
class DismissScreen extends StatelessWidget {
  const DismissScreen({
    required this.data,
    required this.item,
    required this.origin,
    required this.text,
    super.key,
  });

  final UserData data;
  final UnrecognizedItem item;

  /// The app and the moment.
  final String origin;

  /// Null: it is not on this device.
  final String? text;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final ThemeData(:colorScheme, :textTheme) = Theme.of(context);

    return CommandForm(
      data: data,
      command: (id) => DismissUnrecognized(id, reviewItemId: item.id),
      header: (_) => BackHeader(title: texts.unrecognizedDismissTitle),
      label: texts.unrecognizedDismiss,
      runningLabel: texts.saving,
      isDestructive: true,
      onDone: () => Navigator.of(context).pop(true),
      secondary: ({required mayBeApplied}) => TextButton(
        onPressed: mayBeApplied ? null : () => Navigator.of(context).pop(),
        child: Text(texts.endDeviceKeep),
      ),
      builder: (_, _) => [
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpace.inline,
            children: [
              Text(
                origin,
                style: textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              if (text case final text?) Text(text),
            ],
          ),
        ),
        WarningBlock(
          tone: Tone.warn,
          title: _isExpense(text)
              ? texts.unrecognizedDismissExpense
              : texts.unrecognizedDismissText,
        ),
      ],
    );
  }

  static bool _isExpense(String? text) =>
      text != null &&
      text.length <= maxBankTextLength &&
      wordsOf(text).any((word) => word.kind == WordKind.expense) &&
      canBeExpense(text);
}
