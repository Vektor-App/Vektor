import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../feed/can_spend.dart';
import '../whole_words.dart';

/// The status of the cushion, before and after.
class StatusLine extends StatelessWidget {
  const StatusLine({required this.was, required this.became, super.key});

  final String was;
  final String became;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    final style = textTheme.bodyLarge!;

    return EndLine(
      label: texts.spendStatus,
      style: textTheme.bodyMedium!,
      end: Semantics(
        label: texts.transactionBecameSpoken(was, became),
        excludeSemantics: true,
        // The words are long: each can have a line of its own.
        child: Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 4,
          children: [
            WholeWords(was, style: style),
            const Icon(Icons.arrow_forward_rounded, size: 16),
            WholeWords(became, style: style),
          ],
        ),
      ),
    );
  }
}
