import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../import/pdf_reader.dart';
import '../../parse/statement_parser.dart';
import '../../parse/statement_trial.dart';
import '../app_card.dart';
import '../control.dart';
import '../day_text.dart';
import '../import/statement_text.dart';
import '../money_text.dart';
import '../review/review_card.dart' show signedText;
import '../screen_layout.dart';
import '../theme.dart';
import '../tone.dart';
import '../warning_block.dart';
import '../whole_words.dart';

/// What the template reads in the file of the user, and what it does not.
class StatementTrialCard extends StatefulWidget {
  const StatementTrialCard({
    required this.trial,
    required this.failure,
    required this.fileName,
    required this.today,
    required this.isReading,
    required this.columnsWere,
    required this.onAnother,
    required this.onBalanceOff,
    super.key,
  });

  /// The last one, also while the next one [isReading]. Null when there is no
  /// file, or nothing in it can be read.
  final StatementTrial? trial;

  /// The file could not be tried at all.
  final UnreadableReason? failure;

  /// Null: no file is chosen.
  final String? fileName;
  final LocalDate? today;
  final bool isReading;

  /// How many the saved template has, for a table without a header.
  final int? columnsWere;
  final VoidCallback onAnother;
  final VoidCallback onBalanceOff;

  @override
  State<StatementTrialCard> createState() => _StatementTrialCardState();
}

class _StatementTrialCardState extends State<StatementTrialCard> {
  static const _firstLines = 3;
  static const _moreLines = 100;

  var _shown = _firstLines;
  var _shownUnread = _firstLines;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    final StatementTrialCard(
      :trial,
      :failure,
      :fileName,
      :isReading,
      :onAnother,
    ) = widget;
    final statement = trial?.statement;
    final reason = failure ?? trial?.error;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpace.betweenCards,
      children: [
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpace.betweenCards,
            children: [
              Semantics(
                header: true,
                child: WholeWords(
                  texts.templateRecognized,
                  style: textTheme.titleMedium!,
                ),
              ),
              if (fileName != null)
                WholeWords(
                  fileName,
                  style: textTheme.bodySmall!.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              if (isReading)
                Semantics(liveRegion: true, child: Text(texts.sampleReading))
              else if (fileName == null)
                Text(texts.statementSampleNone)
              else if (statement != null)
                ..._buildStatement(texts, statement)
              else if (reason == null && trial != null)
                Text(texts.statementTrialMissing),
              SecondaryButton(
                label: fileName == null
                    ? texts.statementSampleChoose
                    : texts.statementSampleAnother,
                onPressed: onAnother,
              ),
            ],
          ),
        ),
        if (!isReading) ..._buildDoubts(texts, reason),
      ],
    );
  }

  List<Widget> _buildStatement(
    AppLocalizations texts,
    ParsedStatement statement,
  ) {
    final ParsedStatement(:lines, :unparsed, :balance) = statement;
    final reasons = <UnparsedReason, int>{};
    for (final (lineNo: _, text: _, :reason) in unparsed) {
      reasons[reason] = (reasons[reason] ?? 0) + 1;
    }
    final muted = Theme.of(context).textTheme.bodySmall
        ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant);

    return [
      if (lines.isNotEmpty)
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: Theme.of(context).scaffoldBackgroundColor,
            borderRadius: const BorderRadius.all(AppRadius.inner),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpace.inline,
            children: [
              for (final line in lines.take(_shown))
                _Line(line: line, today: widget.today!),
            ],
          ),
        ),
      if (lines.length > _shown)
        _more(texts, lines.length - _shown, () => _shown += _moreLines),
      _Value(
        label: texts.statementTrialLines,
        value: texts.statementTrialCount(lines.length, unparsed.length),
      ),
      // Fewer are all seen below.
      if (unparsed.length > _shownUnread)
        for (final MapEntry(key: reason, value: count) in reasons.entries)
          Text(texts.statementTrialReason(count, unparsedText(texts, reason))),
      for (final (:lineNo, :text, :reason) in unparsed.take(_shownUnread))
        MergeSemantics(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(texts.statementLine(lineNo, unparsedText(texts, reason))),
              Text(
                text,
                maxLines: 4,
                overflow: TextOverflow.ellipsis,
                style: muted,
              ),
            ],
          ),
        ),
      if (unparsed.length > _shownUnread)
        _more(
          texts,
          unparsed.length - _shownUnread,
          () => _shownUnread += _moreLines,
        ),
      _Value(
        label: balance == null
            ? texts.templateBalance
            : texts.statementTrialBalanceOn(
                dayText(context, balance.date, today: widget.today!),
              ),
        value: balance == null
            ? texts.statementTrialNoBalance
            : texts.templatePosted(moneyText(context, balance.amount)),
      ),
    ];
  }

  Widget _more(AppLocalizations texts, int rest, VoidCallback onMore) =>
      TextButton(
        onPressed: Locked.of(context) ? null : () => setState(onMore),
        child: Text(texts.statementMore(rest < _moreLines ? rest : _moreLines)),
      );

  List<Widget> _buildDoubts(AppLocalizations texts, UnreadableReason? reason) {
    final StatementTrialCard(
      :trial,
      :failure,
      :fileName,
      :columnsWere,
      :onBalanceOff,
    ) = widget;
    final columns = trial?.fields['columnCount'] as int?;
    final lines = trial?.statement?.lines ?? const [];
    final without = trial?.linesWithoutBalance;

    return [
      if (reason != null)
        WarningBlock(tone: Tone.bad, title: unreadableText(texts, reason))
      else if (fileName != null && trial == null)
        WarningBlock(
          tone: Tone.bad,
          title: texts.statementSampleNoText,
          text: texts.statementSampleNoTextHint,
        ),
      if (trial != null && !trial.isRecognized)
        WarningBlock(
          tone: Tone.warn,
          title: texts.statementTrialOther,
          text: texts.statementTrialOtherText,
        ),
      if (columns != null && columnsWere != null && columns != columnsWere)
        WarningBlock(
          tone: Tone.warn,
          title: texts.statementTrialColumns(columns, columnsWere),
          text: texts.statementTrialColumnsText,
        ),
      if (without != null && without > lines.length)
        WarningBlock(
          tone: Tone.warn,
          title: texts.statementTrialBalance,
          text: texts.statementTrialBalanceText(without),
          actions: [
            TextButton(
              onPressed: onBalanceOff,
              child: Text(texts.statementTrialBalanceOff),
            ),
          ],
        ),
      if (lines.length > 1 && lines.every((line) => line.amount.minor > 0))
        WarningBlock(
          tone: Tone.warn,
          title: texts.statementAllIncome,
          text: texts.statementTrialAllIncomeText,
        ),
    ];
  }
}

class _Line extends StatelessWidget {
  const _Line({required this.line, required this.today});

  final ImportLine line;
  final LocalDate today;

  @override
  Widget build(BuildContext context) {
    final ThemeData(:colorScheme, :textTheme) = Theme.of(context);
    final ImportLine(:amount, :occurredOn, :statementLine) = line;

    return MergeSemantics(
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        spacing: AppSpace.inline,
        children: [
          Text(
            dayText(context, occurredOn, today: today),
            style: textTheme.bodyMedium?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
          WholeWords(statementLine, style: textTheme.bodyMedium!),
          Text(
            signedText(context, amount),
            style: textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w700,
              color: amount.minor > 0 ? AppColors.of(context).ok : null,
            ),
          ),
        ],
      ),
    );
  }
}

class _Value extends StatelessWidget {
  const _Value({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final ThemeData(:colorScheme, :textTheme) = Theme.of(context);

    return MergeSemantics(
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        spacing: AppSpace.inline,
        children: [
          Text(
            label,
            style: textTheme.bodyMedium?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
          Text(
            value,
            style: textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}
