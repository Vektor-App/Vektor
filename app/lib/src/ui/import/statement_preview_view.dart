import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart' hide Chip;
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../import/statement_import.dart';
import '../../parse/statement_parser.dart';
import '../app_card.dart';
import '../chip.dart';
import '../day_text.dart';
import '../money_text.dart';
import '../pill.dart';
import '../read_whole.dart';
import '../review/review_card.dart';
import '../screen_layout.dart';
import '../section.dart';
import '../sun_block.dart';
import '../theme.dart';
import '../tone.dart';
import '../warning_block.dart';
import '../whole_words.dart';
import 'statement_text.dart';
import 'statement_unread.dart';

/// The list beside the rest: it is at least as wide as a phone.
const _twoColumnsFrom =
    2 * Section.width + AppSpace.cardPadding + 2 * AppSpace.screenEdge;

typedef AccountBalance = ({Money now, LocalDate day});

/// What is in the statement, and what the import would do with every line of it.
class StatementPreviewView extends StatefulWidget {
  const StatementPreviewView({
    required this.preview,
    required this.accountName,
    required this.template,
    required this.today,
    required this.balance,
    required this.onBack,
    required this.refusal,
    required this.actions,
    super.key,
  });

  final StatementPreview preview;
  final String accountName;

  /// Null when it was deleted meanwhile.
  final StatementTemplate? template;
  final LocalDate today;

  /// Of the account now, and the day that it is of. Null until it is known.
  final AccountBalance? balance;
  final VoidCallback onBack;

  /// Why the last action was refused.
  final Widget? refusal;
  final List<Widget> actions;

  @override
  State<StatementPreviewView> createState() => _StatementPreviewViewState();
}

class _StatementPreviewViewState extends State<StatementPreviewView> {
  ImportLineStatus? _chosen;
  var _shownLines = firstLines;

  void _handleStatus(ImportLineStatus status) => setState(() {
    _chosen = status;
    _shownLines = firstLines;
  });

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final StatementPreviewView(:preview, :today, :refusal) = widget;
    final StatementPreview(:statement, :result, :isEmpty) = preview;
    final signature = signatureText(texts, preview.signature);
    final header = BackHeader(
      title: isEmpty ? texts.statementEmpty : texts.statementCheck,
      subtitle: preview.file.name,
      onBack: widget.onBack,
    );
    // Until the server has answered the lines say nothing of the import: what is
    // wrong and what to do stand first then, not below all of them.
    final isChecked = isEmpty || result != null;
    final actions = [?refusal, ...widget.actions];
    final notes = [
      if (!isChecked) ...actions,
      if (isEmpty)
        WarningBlock(
          tone: Tone.warn,
          title: texts.statementEmpty,
          text: texts.statementEmptyText,
        )
      else ...[
        _Summary(
          statement: statement,
          added: _added,
          hasNew: result == null || hasNew(preview),
          accountName: widget.accountName,
          today: today,
        ),
        if (signature != null)
          WarningBlock(
            tone: Tone.bad,
            title: signature.title,
            text: signature.text,
          ),
      ],
      ..._doubts(texts),
    ];
    final lines = result == null || statement.lines.isEmpty
        ? const <Widget>[]
        : _lines(texts, result);
    final rest = [
      if (statement.unparsed.isNotEmpty)
        StatementUnread(statement.unparsed, title: texts.statementLeftOut),
      if (!isEmpty) ...[
        _Balance(statement: statement, account: widget.balance, today: today),
        WarningBlock(
          tone: Tone.info,
          title: texts.statementSaved,
          text: texts.statementSavedText(preview.file.name),
        ),
      ],
    ];

    return LayoutBuilder(
      builder: (context, constraints) =>
          constraints.maxWidth < _twoColumnsFrom || lines.isEmpty
          ? ScreenLayout(
              header: header,
              actions: isChecked ? actions : const [],
              children: [...notes, ...lines, ...rest],
            )
          : Scaffold(
              body: SafeArea(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth: 3 * Section.width,
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          width: Section.width,
                          child: Column(
                            children: [
                              Expanded(
                                child: _Column([header, ...notes, ...rest]),
                              ),
                              // Always seen, however long the lists are.
                              ConstrainedBox(
                                constraints: BoxConstraints(
                                  maxHeight: constraints.maxHeight / 2,
                                ),
                                child: _Column(actions),
                              ),
                            ],
                          ),
                        ),
                        Expanded(child: _Column(lines, isPrimary: true)),
                      ],
                    ),
                  ),
                ),
              ),
            ),
    );
  }

  /// The sum of the lines that will be recorded for sure. Null when there are
  /// none, or it is not known yet.
  Money? get _added {
    final StatementPreview(:statement, :result) = widget.preview;
    final amounts = [
      if (result != null)
        for (final (index, line) in result.lines.indexed)
          if (line.status == ImportLineStatus.added)
            statement.lines[index].amount,
    ];

    return amounts.isEmpty ? null : amounts.reduce((sum, next) => sum + next);
  }

  /// What a template can read wrongly without a word.
  List<Widget> _doubts(AppLocalizations texts) {
    final ParsedStatement(:lines, :hasOtherFiles) = widget.preview.statement;
    final template = widget.template;
    final status = template == null ? null : statusColumn(template);

    return [
      if (lines.length > 1 && lines.every((line) => line.amount.minor > 0))
        WarningBlock(
          tone: Tone.warn,
          title: texts.statementAllIncome,
          text: texts.statementAllIncomeText,
        ),
      if (status != null && lines.isNotEmpty)
        WarningBlock(
          tone: Tone.warn,
          title: texts.statementStatus(status),
          text: texts.statementStatusText,
        ),
      if (hasOtherFiles)
        WarningBlock(
          tone: Tone.warn,
          title: texts.statementOthers,
          text: texts.statementOthersText,
        ),
      if (template?.dateFormat == 'dd.MM' && lines.isNotEmpty)
        WarningBlock(
          tone: Tone.warn,
          title: texts.statementNoYear,
          text: texts.statementNoYearText,
        ),
    ];
  }

  List<Widget> _lines(AppLocalizations texts, ImportPreview result) {
    final all = widget.preview.statement.lines;
    final byStatus = <ImportLineStatus, List<_Line>>{};
    for (final (index, (lineNo: _, :status, :isForReview))
        in result.lines.indexed) {
      (byStatus[status] ??= []).add((
        line: all[index],
        isForReview: isForReview,
      ));
    }

    final statuses = [
      for (final status in ImportLineStatus.values)
        if (byStatus.containsKey(status)) status,
    ];
    final chosen = _chosen ?? statuses.first;
    final lines = byStatus[chosen]!;
    final reviewCount = lines.where((line) => line.isForReview).length;
    final rest = lines.length - _shownLines;

    return [
      Wrap(
        spacing: AppSpace.inline,
        runSpacing: AppSpace.inline,
        children: [
          for (final status in statuses)
            Chip(
              label: _label(texts, status, byStatus[status]!.length),
              isSelected: status == chosen,
              onTap: () => _handleStatus(status),
            ),
        ],
      ),
      AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSpace.betweenCards,
          children: [
            Text(switch (chosen) {
              ImportLineStatus.added => texts.statementNewNote(reviewCount),
              ImportLineStatus.known => texts.statementKnownNote,
              ImportLineStatus.duplicate => texts.statementSameNote,
              ImportLineStatus.hold => texts.statementHoldNote,
            }),
            for (final (:line, :isForReview) in lines.take(_shownLines))
              _LineRow(
                line: line,
                isForReview: isForReview,
                today: widget.today,
              ),
            if (rest > 0)
              TextButton(
                onPressed: () => setState(() => _shownLines += moreLines),
                child: Text(
                  texts.statementMore(rest < moreLines ? rest : moreLines),
                ),
              ),
          ],
        ),
      ),
    ];
  }

  static String _label(
    AppLocalizations texts,
    ImportLineStatus status,
    int count,
  ) => switch (status) {
    ImportLineStatus.added => texts.statementNew(count),
    ImportLineStatus.known => texts.statementKnown(count),
    ImportLineStatus.duplicate => texts.statementSame(count),
    ImportLineStatus.hold => texts.statementHold(count),
  };
}

typedef _Line = ({ImportLine line, bool isForReview});

class _Column extends StatelessWidget {
  const _Column(this.children, {this.isPrimary = false});

  final List<Widget> children;

  /// The keys of the keyboard scroll this one.
  final bool isPrimary;

  @override
  Widget build(BuildContext context) => ReadWhole(
    child: SingleChildScrollView(
      primary: isPrimary,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpace.screenEdge,
        vertical: AppSpace.cardPadding,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpace.betweenCards,
        children: children,
      ),
    ),
  );
}

class _Summary extends StatelessWidget {
  const _Summary({
    required this.statement,
    required this.added,
    required this.hasNew,
    required this.accountName,
    required this.today,
  });

  final ParsedStatement statement;

  /// The sum of the new lines. Null when there are none, or nobody has said yet
  /// which they are.
  final Money? added;
  final bool hasNew;
  final String accountName;
  final LocalDate today;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final ParsedStatement(:lines, :unparsed, :period) = statement;
    String day(LocalDate day) => dayText(context, day, today: today);

    return SunBlock(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpace.betweenCards,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: AppSpace.cardPadding,
            children: [
              _Count(
                count: lines.length,
                label: texts.statementRead(lines.length),
              ),
              _Count(count: unparsed.length, label: texts.statementUnread),
            ],
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                period == null
                    ? accountName
                    : texts.statementPeriod(
                        accountName,
                        day(period.from),
                        day(period.to),
                      ),
              ),
              if (added case final added?)
                Text(texts.statementTotal(signedText(context, added)))
              else if (!hasNew && lines.isNotEmpty)
                Text(texts.statementNoNew),
            ],
          ),
        ],
      ),
    );
  }
}

class _Count extends StatelessWidget {
  const _Count({required this.count, required this.label});

  final int count;
  final String label;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Builder(
      builder: (context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              NumberFormat.decimalPattern(
                Localizations.localeOf(context).toLanguageTag(),
              ).format(count),
              style: Theme.of(context).textTheme.displayMedium,
            ),
          ),
          Text(label),
        ],
      ),
    ),
  );
}

class _LineRow extends StatelessWidget {
  const _LineRow({
    required this.line,
    required this.isForReview,
    required this.today,
  });

  final ImportLine line;
  final bool isForReview;
  final LocalDate today;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final ThemeData(:colorScheme, :textTheme) = Theme.of(context);
    final ImportLine(:amount, :statementLine, :occurredOn) = line;

    return MergeSemantics(
      // With a long name or a large font the amount goes to the next line.
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        spacing: AppSpace.inline,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              WholeWords(statementLine, style: textTheme.bodyLarge!),
              Text(
                dayText(context, occurredOn, today: today),
                style: textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              if (isForReview)
                Pill(label: texts.transactionToReview, tone: Tone.info),
            ],
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              signedText(context, amount),
              style: textTheme.bodyLarge?.copyWith(
                fontWeight: FontWeight.w700,
                color: amount.minor > 0 ? AppColors.of(context).ok : null,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// What becomes of the balance of the account.
class _Balance extends StatelessWidget {
  const _Balance({
    required this.statement,
    required this.account,
    required this.today,
  });

  final ParsedStatement statement;
  final AccountBalance? account;
  final LocalDate today;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final ThemeData(:colorScheme, :textTheme) = Theme.of(context);
    final balance = statement.balance;
    final title = balance == null
        ? texts.statementNoBalance
        : texts.statementBalance(
            dayText(context, balance.date, today: today),
            moneyText(context, balance.amount),
          );

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
          Text(
            _note(context, texts),
            style: textTheme.bodySmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }

  /// The balance of a statement is that at the end of its day, so it is newer
  /// than any other one of that day (spec.md, "Account balance").
  String _note(BuildContext context, AppLocalizations texts) {
    final ParsedStatement(:balance, :period) = statement;
    final account = this.account;
    if (account == null) {
      return balance == null
          ? texts.statementNoBalanceNote
          : texts.statementBalanceNote;
    }

    final (now: money, :day) = account;
    final now = moneyText(context, money);

    if (balance != null && balance.date.compareTo(day) >= 0) {
      return texts.statementBalanceNew(
        now,
        moneyText(context, balance.amount),
        dayText(context, balance.date, today: today),
      );
    }
    if (period != null && period.to.compareTo(day) > 0) {
      return texts.statementBalanceLater(
        now,
        dayText(context, day, today: today),
      );
    }

    return balance == null
        ? texts.statementBalanceKept(now)
        : texts.statementBalanceOld(now);
  }
}
