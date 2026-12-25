import 'dart:math' show max;

import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../app_card.dart';
import '../control.dart';
import '../day_text.dart';
import '../feed/can_spend.dart';
import '../money_text.dart';
import '../plan/one_offs.dart';
import '../plan/plan_item_name.dart';
import '../savings/savings_text.dart';
import '../sun_block.dart';
import '../theme.dart';
import '../whole_words.dart';
import 'payout_text.dart';

/// The payout, and how much of it goes where.
class AllocationSum extends StatelessWidget {
  const AllocationSum({
    required this.label,
    required this.amount,
    required this.note,
    required this.allocation,
    super.key,
  });

  final String label;
  final Money amount;
  final String? note;

  /// Null: it is not known yet.
  final AllocationView? allocation;

  @override
  Widget build(BuildContext context) => SunBlock(
    child: Builder(
      builder: (context) {
        final textTheme = Theme.of(context).textTheme;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSpace.inline,
          children: [
            MergeSemantics(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(label, style: textTheme.titleMedium),
                  MainNumber(amount: amount, style: textTheme.displayMedium),
                  if (note case final note?)
                    Text(note, style: textTheme.bodyMedium),
                ],
              ),
            ),
            if (allocation case final allocation? when amount.minor > 0)
              _Shares(allocation: allocation),
          ],
        );
      },
    ),
  );
}

/// The parts of the payout in the order of the list under it. The numbers are
/// there, so a screen reader does not hear it.
class _Shares extends StatelessWidget {
  const _Shares({required this.allocation});

  final AllocationView allocation;

  @override
  Widget build(BuildContext context) {
    final AllocationView(:deductions, :free) = allocation;
    final color = Theme.of(context).colorScheme.onSurface;
    final parts = [
      for (final PayoutDeduction(:kind, :amount, :items) in deductions)
        if (kind == PayoutDeductionKind.contributions)
          for (final item in items) item.amount.minor.abs()
        else
          amount.minor.abs(),
    ].where((minor) => minor > 0).toList();
    final all = parts.fold(max(free.minor, 0), (sum, minor) => sum + minor);
    int share(int minor) => max(1, minor * 1000 ~/ max(all, 1));

    return ExcludeSemantics(
      child: SizedBox(
        height: 12,
        child: Row(
          spacing: 3,
          children: [
            for (final (i, minor) in parts.indexed)
              Expanded(
                flex: share(minor),
                child: _part(color.withValues(alpha: max(0.4, 1 - i * 0.12))),
              ),
            if (free.minor > 0)
              Expanded(
                flex: share(free.minor),
                child: _part(color.withValues(alpha: 0.15)),
              ),
          ],
        ),
      ),
    );
  }

  Widget _part(Color color) => DecoratedBox(
    decoration: ShapeDecoration(color: color, shape: const StadiumBorder()),
    child: const SizedBox.expand(),
  );
}

/// The plan of the period by its items. The payments are one line that opens.
class AllocationCard extends StatefulWidget {
  const AllocationCard({
    required this.allocation,
    required this.plan,
    required this.oneOffs,
    this.onEdit,
    super.key,
  });

  final AllocationView allocation;
  final List<PlanItem> plan;

  /// Null until they are read.
  final OneOffs? oneOffs;

  /// Null: the amounts are only shown.
  final void Function(CanSpendItem item, String name)? onEdit;

  @override
  State<AllocationCard> createState() => _AllocationCardState();
}

class _AllocationCardState extends State<AllocationCard> {
  var _isOpen = false;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    final AllocationCard(:allocation, :onEdit) = widget;
    final AllocationView(:deductions, :cuts) = allocation;
    final offers = {for (final cut in cuts) cut.item: cut.to};

    return AppCard(
      hasRows: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 2,
        children: [
          if (deductions.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppCard.rowPadding,
              ),
              child: Text(texts.payoutNothingOut),
            ),
          for (final PayoutDeduction(:kind, :amount, :items) in deductions) ...[
            if (kind == PayoutDeductionKind.payments)
              MergeSemantics(
                child: Semantics(
                  expanded: _isOpen,
                  child: Control(
                    onTap: () => setState(() => _isOpen = !_isOpen),
                    padding: _rowPadding,
                    child: _Line(
                      label: texts.payoutPayments,
                      amount: _positive(amount),
                      style: textTheme.bodyLarge!,
                      icon: _isOpen
                          ? Icons.expand_less_rounded
                          : Icons.expand_more_rounded,
                    ),
                  ),
                ),
              ),
            if (kind != PayoutDeductionKind.payments || _isOpen)
              for (final item in items)
                _row(
                  item,
                  allocationItemName(
                    context,
                    widget.plan,
                    kind,
                    item,
                    oneOffs: widget.oneOffs,
                  ),
                  offers[ItemRef(item.id, item.occurrence)],
                  onEdit,
                ),
          ],
        ],
      ),
    );
  }

  Widget _row(
    CanSpendItem item,
    String name,
    Money? offer,
    void Function(CanSpendItem item, String name)? onEdit,
  ) {
    final line = _Line(
      label: name,
      amount: _positive(item.amount),
      offer: offer,
      style: Theme.of(context).textTheme.bodyLarge!,
      icon: onEdit == null ? null : Icons.edit_outlined,
    );

    return onEdit == null
        ? MergeSemantics(
            child: Padding(padding: _rowPadding, child: line),
          )
        : Control(
            onTap: () => onEdit(item, name),
            padding: _rowPadding,
            child: line,
          );
  }
}

const _rowPadding = EdgeInsets.symmetric(
  horizontal: AppCard.rowPadding,
  vertical: 4,
);

/// `Laptop`, `Gym, Dec 10`. An event that was moved has the day of [oneOffs].
String allocationItemName(
  BuildContext context,
  List<PlanItem> plan,
  PayoutDeductionKind kind,
  CanSpendItem item, {
  OneOffs? oneOffs,
}) {
  final texts = AppLocalizations.of(context);
  final date = item.occurrence;

  return switch (kind) {
    PayoutDeductionKind.payments when date != null => switch (paymentOn(
      plan,
      item.id,
      date,
    )?.name) {
      null => texts.breakdownPayment(dayText(context, date, today: date)),
      final name => '$name, ${dayText(context, date, today: date)}',
    },
    PayoutDeductionKind.events when date != null =>
      '${eventOn(plan, item.id, date)?.name ?? texts.eventKind}, '
          '${eventDayText(context, oneOffs, ItemRef(item.id, date), eventOn(plan, item.id, date), today: date)}',
    PayoutDeductionKind.contributions => potName(texts, plan, item.id),
    _ => deductionText(texts, kind),
  };
}

Money _positive(Money amount) => Money(amount.minor.abs(), amount.currency);

class _Line extends StatelessWidget {
  const _Line({
    required this.label,
    required this.amount,
    required this.style,
    required this.icon,
    this.offer,
  });

  final String label;
  final Money amount;

  /// Less than the [amount], until the user accepts it.
  final Money? offer;
  final TextStyle style;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final ThemeData(:colorScheme, :scaffoldBackgroundColor) = Theme.of(context);
    final AppColors(:sunSoft, :sunDeep, :warn) = AppColors.of(context);
    final offer = this.offer;
    final bold = style.copyWith(fontWeight: FontWeight.w700);

    return Row(
      spacing: AppSpace.inline,
      children: [
        Expanded(
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: AppSpace.inline,
            children: [
              WholeWords(label, style: style),
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: AppSpace.inline,
                children: [
                  if (offer != null)
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        moneyText(context, amount),
                        style: style.copyWith(
                          color: colorScheme.onSurfaceVariant,
                          decoration: TextDecoration.lineThrough,
                        ),
                      ),
                    ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    decoration: ShapeDecoration(
                      color: offer == null ? scaffoldBackgroundColor : sunSoft,
                      shape: StadiumBorder(
                        side: offer == null
                            ? BorderSide.none
                            : BorderSide(color: sunDeep, width: 2),
                      ),
                    ),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        moneyText(context, offer ?? amount),
                        semanticsLabel: offer == null
                            ? null
                            : AppLocalizations.of(context)
                                  .payoutOffered(moneyText(context, offer)),
                        style: offer == null
                            ? bold
                            : bold.copyWith(color: warn),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        if (icon case final icon?)
          Icon(icon, size: 20, color: colorScheme.onSurfaceVariant),
      ],
    );
  }
}
