import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../money_text.dart';
import '../theme.dart';
import '../whole_words.dart';

/// Where today is to the next payout.
enum PayoutDay {
  /// There is no payout schedule.
  none,
  ahead,
  today,
  delayed;

  /// Without a connection the days go on, so [view] can be of a day before.
  static PayoutDay of(CanSpendView view, LocalDate today) {
    final payout = view.nextExpectedPayout;
    if (payout == null) return none;
    if (view.delayed) return delayed;

    return switch (today.daysUntil(payout)) {
      > 0 => ahead,
      0 => PayoutDay.today,
      _ => delayed,
    };
  }
}

String termText(AppLocalizations texts, CanSpendTermKind kind) =>
    switch (kind) {
      CanSpendTermKind.balances => texts.breakdownAccounts,
      CanSpendTermKind.reserve => texts.breakdownReserve,
      CanSpendTermKind.contributions => texts.breakdownContributions,
      CanSpendTermKind.payments => texts.breakdownPayments,
      CanSpendTermKind.events => texts.payoutEvents,
      CanSpendTermKind.line => texts.payoutLine,
      CanSpendTermKind.debts => texts.breakdownDebts,
    };

/// The main number of a screen, always whole: a long one gets smaller.
class MainNumber extends StatelessWidget {
  const MainNumber({required this.amount, required this.style, super.key});

  final Money amount;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    alignment: AlignmentDirectional.centerStart,
    child: Text(
      moneyText(context, amount),
      style: amount.isNegative
          ? style?.copyWith(color: Theme.of(context).colorScheme.error)
          : style,
    ),
  );
}

/// What an amount is of, and the amount at the end of the line.
class AmountLine extends StatelessWidget {
  const AmountLine({
    required this.label,
    required this.amount,
    required this.style,
    this.amountStyle,
    super.key,
  });

  final String label;
  final Money amount;
  final TextStyle style;

  /// The [style] by default.
  final TextStyle? amountStyle;

  @override
  Widget build(BuildContext context) => EndLine(
    label: label,
    style: style,
    end: FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(moneyText(context, amount), style: amountStyle ?? style),
    ),
  );
}

/// The same with anything at the end.
class EndLine extends StatelessWidget {
  const EndLine({
    required this.label,
    required this.style,
    required this.end,
    super.key,
  });

  final String label;
  final TextStyle style;
  final Widget end;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    // With a large font the end goes to the next line.
    child: Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: AppSpace.inline,
      children: [
        WholeWords(label, style: style),
        end,
      ],
    ),
  );
}
