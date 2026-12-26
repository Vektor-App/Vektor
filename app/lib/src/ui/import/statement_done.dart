import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../import/statement_import.dart';
import '../app_card.dart';
import '../day_text.dart';
import '../empty_state.dart';
import '../entry.dart';
import '../money_text.dart';
import '../screen_layout.dart';
import '../theme.dart';
import 'statement_unread.dart';

/// What the import has recorded, and what is left to do.
class StatementDone extends StatelessWidget {
  const StatementDone({
    required this.preview,
    required this.today,
    required this.onReview,
    required this.onFeed,
    required this.onAgain,
    super.key,
  });

  final StatementPreview preview;
  final LocalDate today;
  final VoidCallback onReview;
  final VoidCallback onFeed;

  /// Another file.
  final VoidCallback onAgain;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final StatementPreview(:file, :statement, :result) = preview;
    final lines = result!.lines;
    int count(ImportLineStatus status) =>
        lines.where((line) => line.status == status).length;

    final known = count(ImportLineStatus.known);
    final forReview = lines.where((line) => line.isForReview).length;
    final same = count(ImportLineStatus.duplicate);
    final holds = count(ImportLineStatus.hold);
    final balance = statement.balance;
    final toReview = [
      if (forReview > 0) texts.statementReview(forReview),
      if (same > 0) texts.statementReviewSame(same),
      if (holds > 0) texts.statementReviewHold(holds),
    ];

    return ScreenLayout(
      header: BackHeader(title: texts.statementDone, subtitle: file.name),
      actions: [
        if (toReview.isNotEmpty)
          MainButton(label: texts.rerunReview, onPressed: onReview)
        else
          MainButton(label: texts.statementToFeed, onPressed: onFeed),
        if (toReview.isNotEmpty)
          TextButton(onPressed: onFeed, child: Text(texts.statementToFeed)),
        TextButton(onPressed: onAgain, child: Text(texts.statementAgain)),
      ],
      children: [
        Semantics(
          liveRegion: true,
          child: EmptyState(
            title: texts.statementRecorded(count(ImportLineStatus.added)),
            text: known == 0
                ? texts.statementDoneText
                : texts.statementKnownDone(known),
            isDone: true,
          ),
        ),
        if (toReview.isNotEmpty)
          AppCard(
            hasRows: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSpace.inline,
              children: [
                for (final title in toReview)
                  Entry(title: title, onTap: onReview),
              ],
            ),
          ),
        if (balance != null || statement.unparsed.isNotEmpty)
          AppCard(
            hasRows: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSpace.inline,
              children: [
                if (balance case (:final amount, :final date))
                  Entry(
                    title: texts.statementBalanceOn(
                      dayText(context, date, today: today),
                    ),
                    value: moneyText(context, amount),
                    onTap: null,
                  ),
                if (statement.unparsed.length case final count when count > 0)
                  Entry(
                    title: texts.statementUnreadLines,
                    value: '$count',
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (context) => ScreenLayout(
                          header: BackHeader(
                            title: texts.statementUnreadLines,
                            subtitle: file.name,
                          ),
                          children: [
                            StatementUnread(
                              statement.unparsed,
                              title: texts.statementWasLeftOut,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}
