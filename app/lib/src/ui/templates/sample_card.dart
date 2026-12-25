import 'package:material_ui/material_ui.dart' hide Chip;
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../parse/bank_reading.dart' show Span;
import '../../parse/own_words.dart';
import '../../parse/template_preview.dart';
import '../app_card.dart';
import '../chip.dart';
import '../money_text.dart';
import '../seen_whole.dart';
import '../theme.dart';
import '../tone.dart';
import '../warning_block.dart';
import '../whole_words.dart';
import 'own_word_rows.dart';
import 'tried_sample.dart';

/// `TemplatePreview`: a text of the bank with what is recognized in it, or why
/// it is not and what the user can do.
class SampleCard extends StatelessWidget {
  const SampleCard({
    required this.sample,
    required this.currency,
    required this.words,
    required this.names,
    required this.onWord,
    required this.onRemoveWord,
    required this.onShop,
    required this.onRemove,
    super.key,
  });

  final TriedSample sample;

  /// Of the accounts.
  final Currency currency;

  /// The own ones of the template that are in this text.
  final List<OwnWord> words;

  /// The words that the user has called names, in small letters.
  final Set<String> names;

  /// Null: the template cannot be changed here now.
  final ValueChanged<String>? onWord;
  final ValueChanged<String>? onRemoveWord;
  final ValueChanged<ShopMark>? onShop;

  /// Null for the only one.
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final SamplePreview(
      :text,
      :parsed,
      :reason,
      words: unknown,
      :marks,
      :shop,
    ) = sample.preview;

    bool isName(String word) => names.contains(word.toLowerCase());
    final toExplain = [
      for (final word in unknown)
        if (!isName(word)) word,
    ];
    final named = [
      for (final word in unknown)
        if (isName(word)) texts.wordIsName(word),
    ];

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpace.betweenCards,
        children: [
          if (reason != null)
            SeenWhole(
              child: WarningBlock(
                tone: Tone.warn,
                title: texts.unreadTitle,
                text: [
                  // It asks to tap a word.
                  if (named.isEmpty || toExplain.isNotEmpty)
                    _reasonText(texts, reason),
                  ...named,
                ].join('\n'),
              ),
            ),
          _MarkedText(text: text, marks: marks),
          if (words.isNotEmpty)
            OwnWordRows(words: words, onRemove: onRemoveWord),
          if (parsed != null) _Parsed(parsed: parsed),
          if (toExplain.isNotEmpty)
            Wrap(
              spacing: AppSpace.inline,
              runSpacing: AppSpace.inline,
              children: [
                for (final word in toExplain)
                  Chip(
                    label: word,
                    isSelected: false,
                    onTap: onWord == null ? null : () => onWord!(word),
                  ),
              ],
            ),
          if (shop != null)
            TextButton(
              onPressed: onShop == null ? null : () => onShop!(shop),
              child: Text(texts.unreadShop(shop.name)),
            ),
          if (onRemove != null)
            TextButton(onPressed: onRemove, child: Text(texts.sampleRemove)),
        ],
      ),
    );
  }

  String _reasonText(AppLocalizations texts, UnreadReason reason) =>
      switch (reason) {
        UnreadReason.skipped => texts.unreadSkipped,
        UnreadReason.tooLong => texts.unreadTooLong,
        UnreadReason.notDone => texts.unreadNotDone(sample.preview.word!),
        UnreadReason.noAmount => texts.unreadNoAmount,
        UnreadReason.unknownWords => texts.unreadWords,
        UnreadReason.otherNumbers => texts.unreadNumbers,
        UnreadReason.otherCurrency => texts.unreadCurrency(currency.code),
        UnreadReason.noSign =>
          sample.preview.words.isEmpty
              ? texts.unreadSignNone
              : texts.unreadSign,
        UnreadReason.contradiction => _conflictText(texts),
        UnreadReason.unclear => texts.unreadUnclear,
        UnreadReason.tooSlow => texts.unreadSlow,
      };

  String _conflictText(AppLocalizations texts) {
    final expense = sample.preview.expense!;
    final income = sample.preview.income!;
    bool isOwn(String text) =>
        words.any((word) => word.text.toLowerCase() == text.toLowerCase());

    return switch ((isOwn(expense), isOwn(income))) {
      (true, true) => texts.unreadConflictBoth(expense, income),
      (true, false) => texts.unreadConflictExpense(expense, income),
      (false, true) => texts.unreadConflictIncome(expense, income),
      (false, false) => texts.unreadConflict(expense, income),
    };
  }
}

class _MarkedText extends StatelessWidget {
  const _MarkedText({required this.text, required this.marks});

  final String text;
  final List<Span> marks;

  @override
  Widget build(BuildContext context) {
    final ThemeData(:textTheme, scaffoldBackgroundColor: fill) = Theme.of(
      context,
    );
    final marked = TextStyle(
      backgroundColor: AppColors.of(context).sunSoft,
      fontWeight: FontWeight.w700,
    );
    final starts = [0, for (final mark in marks) mark.end];
    final ends = [for (final mark in marks) mark.start, text.length];

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      decoration: BoxDecoration(
        color: fill,
        borderRadius: const BorderRadius.all(AppRadius.inner),
      ),
      child: Text.rich(
        TextSpan(
          children: [
            for (final (index, start) in starts.indexed) ...[
              TextSpan(text: text.substring(start, ends[index])),
              if (index < marks.length)
                TextSpan(
                  text: text.substring(marks[index].start, marks[index].end),
                  style: marked,
                ),
            ],
          ],
        ),
        style: textTheme.bodyMedium,
      ),
    );
  }
}

class _Parsed extends StatelessWidget {
  const _Parsed({required this.parsed});

  final ParsedNotification parsed;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final ThemeData(:colorScheme, :textTheme) = Theme.of(context);
    final muted = textTheme.bodyMedium!.copyWith(
      color: colorScheme.onSurfaceVariant,
    );
    final ParsedNotification(
      :amount,
      :merchant,
      :balance,
      :balanceKind,
      :isHold,
    ) = parsed;
    final left = balance == null ? null : moneyText(context, balance);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpace.inline,
      children: [
        for (final (label, value) in [
          (texts.entryAmount, moneyText(context, amount)),
          (texts.templateShop, merchant),
          (
            texts.templateBalance,
            left == null
                ? null
                : balanceKind == BalanceKind.available
                ? texts.templateAvailable(left)
                : texts.templatePosted(left),
          ),
        ])
          MergeSemantics(
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              spacing: AppSpace.inline,
              children: [
                Text(label, style: muted),
                WholeWords(
                  value ?? texts.templateNotFound,
                  style: value == null
                      ? muted
                      : textTheme.bodyMedium!.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                ),
              ],
            ),
          ),
        if (isHold) Text(texts.templateIsHold, style: muted),
      ],
    );
  }
}
