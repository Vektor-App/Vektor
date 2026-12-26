import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../import/statement_import.dart';
import '../app_card.dart';
import '../whole_words.dart';
import 'statement_text.dart';

/// The chosen file, and the account it is for.
class StatementFileCard extends StatelessWidget {
  const StatementFileCard({
    required this.file,
    required this.accountName,
    required this.onChange,
    super.key,
  });

  final StatementFile file;

  /// Null for an account that is gone.
  final String? accountName;

  /// Chooses another file. Null: disabled.
  final VoidCallback? onChange;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final ThemeData(:colorScheme, :textTheme) = Theme.of(context);
    final (:name, :size, accountId: _) = file;

    return AppCard(
      hasRows: true,
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppCard.rowPadding),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                WholeWords(
                  name,
                  style: textTheme.bodyLarge!.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  [
                    ?accountName,
                    if (size != null) fileSizeText(texts, size),
                  ].join(', '),
                  style: textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: onChange,
            child: Text(
              texts.statementChange,
              semanticsLabel: texts.statementChangeSpoken,
            ),
          ),
        ],
      ),
    );
  }
}
