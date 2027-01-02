import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../control.dart';
import '../money_text.dart';
import '../payout/corridor_line.dart';
import '../payout/payout_text.dart';
import '../pill.dart';
import '../review/review_card.dart' show signedText;
import '../savings/savings_text.dart';
import '../theme.dart';
import '../tone.dart';
import '../whole_words.dart';
import 'can_spend.dart';

/// Of the nodes.
const _nodeSize = 28.0;
const _railWidth = 4.0;

/// The payouts ahead, one line for each: at first the nearest ones and the first
/// shortfall. The first one is open, any other opens on a tap (UC-7).
class PayoutRoad extends StatefulWidget {
  const PayoutRoad({
    required this.payouts,
    required this.plan,
    required this.today,
    required this.isDelayed,
    required this.onOpen,
    this.layers = const [],
    super.key,
  });

  /// At least one.
  final List<PayoutView> payouts;
  final List<PlanItem> plan;

  /// Of the user.
  final LocalDate today;

  /// The first one should have come already.
  final bool isDelayed;

  /// Opens the page of a payout.
  final ValueChanged<PayoutView> onOpen;

  /// Of the scenarios that are on. They change nothing else here (AC-203).
  final List<ScenarioLayer> layers;

  @override
  State<PayoutRoad> createState() => _PayoutRoadState();
}

class _PayoutRoadState extends State<PayoutRoad> {
  static const _nearest = 3;

  bool _isAllShown = false;

  /// By their dates, those that are not as at the start.
  final _toggled = <LocalDate>{};

  void _handleToggle(LocalDate date) => setState(() {
    if (!_toggled.remove(date)) _toggled.add(date);
  });

  void _handleShowAll() => setState(() => _isAllShown = !_isAllShown);

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    final PayoutRoad(:payouts, :plan, :today, :isDelayed, :onOpen, :layers) =
        widget;
    final style = textTheme.bodyLarge!.copyWith(fontWeight: FontWeight.w700);
    final days = [
      for (final PayoutView(:expectedDate) in payouts)
        payoutDayText(context, expectedDate, today: today),
    ];
    final short = payouts.indexWhere(
      (payout) => payout.marks.any((mark) => mark is ShortBy),
    );
    final folded = [
      for (var i = 0; i < payouts.length; i++)
        if (i < _nearest || i == short) i,
    ];
    final shown = _isAllShown
        ? [for (var i = 0; i < payouts.length; i++) i]
        : folded;

    return LayoutBuilder(
      builder: (context, constraints) {
        final column = corridorColumn(
          context,
          width: constraints.maxWidth - _nodeSize - _Stop.sides - _Stop.arrow,
          labels: days,
          corridors: [
            for (final payout in payouts) payout.freeBalance,
            for (final layer in layers)
              for (final payout in layer.payouts) payout.freeBalance,
          ],
          style: style,
        );

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.only(left: 10, top: AppSpace.inline),
              child: Semantics(
                header: true,
                child: WholeWords(
                  texts.payoutsFree,
                  style: textTheme.titleLarge!,
                ),
              ),
            ),
            if (column != null)
              Padding(
                padding: const EdgeInsets.only(
                  right: _Stop.arrow + AppSpace.inline,
                ),
                child: CorridorHeader(column: column),
              ),
            for (final i in shown) ...[
              if (i > 0 && !shown.contains(i - 1)) const _LeftOut(),
              _Stop(
                key: ValueKey(payouts[i].expectedDate),
                payout: payouts[i],
                plan: plan,
                day: days[i],
                column: column,
                style: style,
                layers: [
                  for (final layer in layers)
                    for (final LayerPayout(:k, :freeBalance) in layer.payouts)
                      if (k == i + 1)
                        (
                          name: layers.length == 1
                              ? texts.scenarioWith
                              : layer.name,
                          freeBalance: freeBalance,
                        ),
                ],
                isDelayed: isDelayed && i == 0,
                isJoined: shown.contains(i + 1),
                isOpen: (i == 0) != _toggled.contains(payouts[i].expectedDate),
                onToggle: () => _handleToggle(payouts[i].expectedDate),
                onOpen: () => onOpen(payouts[i]),
              ),
            ],
            if (folded.length < payouts.length)
              Padding(
                padding: const EdgeInsets.only(left: _nodeSize),
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: MergeSemantics(
                    child: Semantics(
                      expanded: _isAllShown,
                      child: TextButton(
                        onPressed: _handleShowAll,
                        child: Text(
                          _isAllShown
                              ? texts.payoutsShowFewer
                              : texts.payoutsShowAll(payouts.length),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// Breaks the rail where payouts are left out.
class _LeftOut extends StatelessWidget {
  const _LeftOut();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(
      left: (_nodeSize - _railWidth) / 2,
      top: _railWidth,
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: _railWidth,
      children: [
        for (var i = 0; i < 3; i++)
          SizedBox.square(
            dimension: _railWidth,
            child: ColoredBox(color: AppColors.of(context).rail),
          ),
      ],
    ),
  );
}

class _Stop extends StatelessWidget {
  const _Stop({
    required this.payout,
    required this.plan,
    required this.day,
    required this.column,
    required this.style,
    required this.layers,
    required this.isDelayed,
    required this.isJoined,
    required this.isOpen,
    required this.onToggle,
    required this.onOpen,
    super.key,
  });

  /// Of the line that can be pressed.
  static const sides = 2 * AppSpace.inline;
  static const arrow = 24.0;
  static const _top = 11.0;

  final PayoutView payout;
  final List<PlanItem> plan;
  final String day;

  /// From `corridorColumn`.
  final double? column;
  final TextStyle style;

  /// With each scenario that is on.
  final List<({String name, Corridor freeBalance})> layers;
  final bool isDelayed;

  /// To the next one.
  final bool isJoined;
  final bool isOpen;
  final VoidCallback onToggle;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final ThemeData(:colorScheme, :textTheme) = Theme.of(context);
    final PayoutView(:income, :freeBalance, :marks) = payout;
    final short = marks.whereType<ShortBy>().firstOrNull;
    final height = MediaQuery.textScalerOf(context).scale(style.fontSize!);
    final center = _top + height * style.height! / 2;

    return Stack(
      // The rail goes on to the next node.
      clipBehavior: Clip.none,
      children: [
        if (isJoined)
          Positioned(
            left: (_nodeSize - _railWidth) / 2,
            top: center,
            bottom: -center,
            width: _railWidth,
            child: ColoredBox(color: AppColors.of(context).rail),
          ),
        Positioned(
          top: center - _nodeSize / 2,
          child: _Node(
            tone: short != null
                ? Tone.bad
                : isDelayed
                ? Tone.warn
                : null,
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(left: _nodeSize),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              MergeSemantics(
                child: Semantics(
                  expanded: isOpen,
                  child: Control(
                    onTap: onToggle,
                    padding: const EdgeInsets.symmetric(
                      horizontal: sides / 2,
                      vertical: _top,
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            spacing: 4,
                            children: [
                              CorridorLine(
                                label: day,
                                semanticsLabel: texts.payoutFreeOf(day),
                                corridor: freeBalance,
                                column: column,
                                style: style,
                                isShort: short != null,
                              ),
                              for (final (:name, :freeBalance) in layers)
                                CorridorLine(
                                  label: name,
                                  corridor: freeBalance,
                                  column: column,
                                  style: textTheme.bodyMedium!,
                                  color: AppColors.of(context).warn,
                                ),
                              // A label is always whole.
                              if (isDelayed)
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Pill(
                                    label: texts.payoutDelayed,
                                    tone: Tone.warn,
                                  ),
                                ),
                              if (short case ShortBy(:final amount))
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Pill(
                                    label: texts.payoutShort(
                                      moneyText(context, amount),
                                    ),
                                    tone: Tone.bad,
                                  ),
                                ),
                              for (final mark in marks)
                                if (savingsMarkOf(texts, mark, plan) case (
                                  :final label,
                                  accumulated: _,
                                ))
                                  FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Pill(label: label, tone: Tone.ok),
                                  ),
                              if (income.usual.minor == 0)
                                Text(
                                  texts.payoutIncomeZero,
                                  style: textTheme.bodySmall?.copyWith(
                                    color: colorScheme.onSurfaceVariant,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        Icon(
                          isOpen
                              ? Icons.expand_less_rounded
                              : Icons.expand_more_rounded,
                          size: arrow,
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              if (isOpen)
                Padding(
                  padding: const EdgeInsets.only(
                    left: AppSpace.inline,
                    bottom: AppSpace.inline,
                  ),
                  child: _Groups(payout: payout, day: day, onOpen: onOpen),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Node extends StatelessWidget {
  const _Node({required this.tone});

  /// Null: nothing to look at.
  final Tone? tone;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return SizedBox.square(
      dimension: _nodeSize,
      child: Center(
        child: switch (tone) {
          null => CircleAvatar(radius: 6, backgroundColor: colorScheme.primary),
          final tone => CircleAvatar(
            radius: _nodeSize / 2,
            backgroundColor: tone.colors(context).foreground,
            child: Icon(
              Icons.warning_amber_rounded,
              size: 16,
              color: colorScheme.surface,
            ),
          ),
        },
      ),
    );
  }
}

/// What comes and what goes out, by group.
class _Groups extends StatelessWidget {
  const _Groups({
    required this.payout,
    required this.day,
    required this.onOpen,
  });

  final PayoutView payout;
  final String day;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final ThemeData(:colorScheme, :textTheme) = Theme.of(context);
    final PayoutView(:income, :deductions) = payout;
    final muted = textTheme.bodySmall!.copyWith(
      color: colorScheme.onSurfaceVariant,
    );
    final bold = textTheme.bodySmall!.copyWith(fontWeight: FontWeight.w700);
    const row = EdgeInsets.symmetric(horizontal: 8);

    return Material(
      color: colorScheme.surface,
      borderRadius: const BorderRadius.all(AppRadius.inner),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 14, 8, 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSpace.inline,
          children: [
            Padding(
              padding: row,
              child: EndLine(
                label: texts.incomeExpected,
                style: muted,
                end: WholeWords(
                  income.usual == income.cautious
                      ? moneyText(context, income.usual)
                      : texts.payoutCorridor(
                          moneyText(context, income.cautious),
                          moneyText(context, income.usual),
                        ),
                  style: bold,
                ),
              ),
            ),
            for (final PayoutDeduction(:kind, :amount) in deductions)
              Padding(
                padding: row,
                child: EndLine(
                  label: deductionText(texts, kind),
                  style: muted,
                  end: FittedBox(
                    fit: BoxFit.scaleDown,
                    // What others give back is above zero.
                    child: Text(signedText(context, amount), style: bold),
                  ),
                ),
              ),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                onPressed: onOpen,
                iconAlignment: IconAlignment.end,
                style: TextButton.styleFrom(padding: row),
                icon: const Icon(Icons.chevron_right_rounded, size: 24),
                label: Semantics(
                  label: '${texts.feedMadeOf}, $day',
                  excludeSemantics: true,
                  child: Builder(
                    builder: (context) => WholeWords(
                      texts.feedMadeOf,
                      style: DefaultTextStyle.of(context).style,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
