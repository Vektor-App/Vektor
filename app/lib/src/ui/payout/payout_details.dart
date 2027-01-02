import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../app_card.dart';
import '../card_columns.dart';
import '../day_text.dart';
import '../feed/can_spend.dart';
import '../money_text.dart';
import '../plan/one_offs.dart';
import '../plan/plan_item_name.dart';
import '../review/review_card.dart' show signedText;
import '../savings/savings_text.dart';
import '../theme.dart';
import '../tone.dart';
import '../warning_block.dart';
import 'corridor_line.dart';
import 'payout_text.dart';

/// The cards with the numbers of the payout [index] of the [feed]. They always
/// add up to what is free after it.
List<Widget> payoutCards(
  BuildContext context, {
  required FeedView feed,
  required int index,

  /// Of the user.
  required LocalDate today,

  /// It should have come already.
  required bool isDelayed,
  required List<PlanItem> plan,

  /// The names of the people outside the app by their ids.
  Map<String, String> people = const {},

  /// Null until they are read.
  OneOffs? oneOffs,
}) {
  final texts = AppLocalizations.of(context);
  final ThemeData(:textTheme) = Theme.of(context);
  final PayoutView(:expectedDate, :income, :deductions, :freeBalance, :marks) =
      feed.payouts[index];
  final Corridor(:usual, :cautious) = freeBalance;
  final rows = [..._start(texts, feed, index), (texts.incomeExpected, income)];
  final all = [...rows, (texts.payoutFreeAfter, freeBalance)];

  /// Both cards with corridors have the same columns.
  Widget withColumn(Widget Function(double? column) builder) => LayoutBuilder(
    builder: (context, constraints) => builder(
      corridorColumn(
        context,
        width: constraints.maxWidth,
        labels: [for (final (label, _) in all) label],
        corridors: [for (final (_, corridor) in all) corridor],
        style: textTheme.titleMedium!,
      ),
    ),
  );

  return [
    CardGroup(
      children: [
        if (cautious.isNegative)
          WarningBlock(
            tone: Tone.bad,
            title: usual.isNegative
                ? texts.payoutShortUsual(missingText(context, usual))
                : texts.payoutShortCautious(missingText(context, cautious)),
          ),
        if (isDelayed)
          WarningBlock(
            tone: Tone.warn,
            title: texts.payoutDelayedTitle,
            text: texts.payoutDelayedText(
              payoutDayText(context, expectedDate, today: today),
            ),
          ),
        for (final mark in marks)
          if (savingsMarkOf(texts, mark, plan) case (
            :final label,
            :final accumulated,
          ))
            WarningBlock(
              tone: Tone.ok,
              icon: Icons.flag_outlined,
              title: label,
              text: texts.payoutAccumulated(moneyText(context, accumulated)),
            ),
        if (feed.provisional)
          WarningBlock(tone: Tone.info, title: texts.roadUnsent),
        AppCard(
          child: withColumn(
            (column) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSpace.betweenCards,
              children: [
                if (column != null) CorridorHeader(column: column),
                for (final (label, corridor) in rows)
                  MergeSemantics(
                    child: CorridorLine(
                      label: label,
                      corridor: corridor,
                      column: column,
                      style: textTheme.bodyLarge!,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    ),
    AppCard(
      child: _Deductions(
        deductions: [
          for (final deduction in deductions)
            if (deduction.kind != PayoutDeductionKind.debts) deduction,
        ],
        plan: plan,
        oneOffs: oneOffs,
        today: today,
      ),
    ),
    for (final PayoutDeduction(:kind, :items) in deductions)
      if (kind == PayoutDeductionKind.debts)
        AppCard(
          child: _Debts(items: items, people: people),
        ),
    AppCard(
      child: withColumn(
        (column) => MergeSemantics(
          child: CorridorLine(
            label: texts.payoutFreeAfter,
            corridor: freeBalance,
            column: column,
            style: textTheme.titleMedium!,
            isShort: cautious.isNegative,
          ),
        ),
      ),
    ),
  ];
}

/// What there is before the payout. For the first one it is "can spend" without
/// the everyday spending that is still ahead, unless "can spend" has records
/// that the forecast does not have yet.
List<(String, Corridor)> _start(
  AppLocalizations texts,
  FeedView feed,
  int index,
) {
  if (index > 0) {
    return [(texts.payoutFreeBefore, feed.payouts[index - 1].freeBalance)];
  }

  final PayoutView(:income, :deductions, :freeBalance) = feed.payouts.first;
  final canSpend = feed.canSpend.untilPayout;
  final zero = Money(0, canSpend.currency);
  final left = feed.current.everydayLeft ?? zero;
  var before = freeBalance.usual - income.usual;

  for (final PayoutDeduction(:amount) in deductions) {
    before -= amount;
  }

  Corridor both(Money amount) => Corridor(usual: amount, cautious: amount);

  return canSpend - left == before
      ? [
          (texts.payoutCanSpend, both(canSpend)),
          if (left.minor > 0) (texts.payoutEverydayLeft, both(zero - left)),
        ]
      : [(texts.payoutFreeBefore, both(before))];
}

/// Both ways, so with a sign and in words.
class _Debts extends StatelessWidget {
  const _Debts({required this.items, required this.people});

  final List<CanSpendItem> items;
  final Map<String, String> people;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final TextTheme(:titleMedium, :bodyLarge) = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpace.betweenCards,
      children: [
        Semantics(header: true, child: Text(texts.debts, style: titleMedium)),
        for (final CanSpendItem(:id, :amount, :occurrence) in items)
          EndLine(
            label:
                (amount.isNegative
                ? texts.payoutDebtByMe
                : texts.payoutDebtToMe)(
                  people[id] ?? '',
                  dayText(context, occurrence!, today: occurrence),
                ),
            style: bodyLarge!,
            end: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                signedText(context, amount),
                style: bodyLarge.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
          ),
      ],
    );
  }
}

class _Deductions extends StatelessWidget {
  const _Deductions({
    required this.deductions,
    required this.plan,
    required this.oneOffs,
    required this.today,
  });

  final List<PayoutDeduction> deductions;
  final List<PlanItem> plan;
  final OneOffs? oneOffs;
  final LocalDate today;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final ThemeData(:colorScheme, :textTheme) = Theme.of(context);
    final muted = textTheme.bodySmall!.copyWith(
      color: colorScheme.onSurfaceVariant,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpace.betweenCards,
      children: [
        Semantics(
          header: true,
          child: Text(texts.payoutGoesOut, style: textTheme.titleMedium),
        ),
        if (deductions.isEmpty) Text(texts.payoutNothingOut, style: muted),
        for (final PayoutDeduction(:kind, :amount, :items) in deductions)
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 4,
            children: [
              AmountLine(
                label: deductionText(texts, kind),
                amount: amount,
                style: textTheme.bodyLarge!,
                amountStyle: textTheme.bodyLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (kind == PayoutDeductionKind.payments ||
                  kind == PayoutDeductionKind.events ||
                  kind == PayoutDeductionKind.contributions)
                for (final CanSpendItem(:id, :amount, :occurrence) in items)
                  AmountLine(
                    label: _itemText(context, kind, id, occurrence),
                    amount: Money(0, amount.currency) - amount,
                    style: muted,
                  ),
            ],
          ),
      ],
    );
  }

  String _itemText(
    BuildContext context,
    PayoutDeductionKind kind,
    String id,
    LocalDate? date,
  ) {
    final texts = AppLocalizations.of(context);
    // A contribution has no day of its own.
    if (date == null) return potName(texts, plan, id);

    if (kind == PayoutDeductionKind.events) {
      final event = eventOn(plan, id, date);
      final day = eventDayText(
        context,
        oneOffs,
        ItemRef(id, date),
        event,
        today: date,
      );

      return '${event?.name ?? texts.eventKind}, $day';
    }

    final day = dayText(context, date, today: date);
    final name = paymentOn(plan, id, date)?.name;

    return name == null ? texts.breakdownPayment(day) : '$name, $day';
  }
}
