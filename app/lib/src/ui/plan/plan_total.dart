import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../feed/can_spend.dart';
import '../money_text.dart';
import '../sun_block.dart';
import 'plan_item_name.dart';

/// What each payout has to cover, whatever its month: the payments of every
/// period, the everyday spending and the "people and the unexpected" line.
class PlanTotal extends StatelessWidget {
  const PlanTotal._(
    this._total,
    this._hasOtherPayments,
    this._hasEvents,
    this._income,
  );

  /// Null when there is nothing to add up: a single amount has its own line.
  static PlanTotal? of(List<PlanItem> items, LocalDate day) {
    final now = [
      for (final item in items)
        if (!item.isArchived) ?item.at(day),
    ];
    final amounts = [
      for (final data in now)
        ?switch (data) {
          MandatoryPayment(:final amount, frequency: EveryPeriod()) ||
          EverydaySpending(:final amount) ||
          PeopleLine(:final amount) => amount,
          _ => null,
        },
    ];
    if (amounts.length < 2) return null;

    return PlanTotal._(
      amounts.reduce((sum, amount) => sum + amount),
      now.any(
        (data) => data is MandatoryPayment && data.frequency is! EveryPeriod,
      ),
      now.any((data) => data is YearlyEvent),
      planItemOf<ExpectedIncome>(items, day)?.at(day) as ExpectedIncome?,
    );
  }

  final Money _total;
  final bool _hasOtherPayments;
  final bool _hasEvents;
  final ExpectedIncome? _income;

  @override
  Widget build(BuildContext context) => SunBlock(
    child: Builder(
      builder: (context) {
        final texts = AppLocalizations.of(context);
        final textTheme = Theme.of(context).textTheme;

        return MergeSemantics(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(texts.planCover, style: textTheme.titleMedium),
              MainNumber(amount: _total, style: textTheme.displayMedium),
              Text(
                [
                  if (_hasEvents) texts.planCoverNoEvents,
                  if (_hasOtherPayments) texts.planCoverNoPayments,
                  if (_income case ExpectedIncome(
                    :final usual,
                    :final cautious,
                  ))
                    texts.planCoverIncome(
                      moneyText(context, cautious.amount()),
                      moneyText(context, usual.amount()),
                    ),
                ].join(' '),
                style: textTheme.bodyMedium,
              ),
            ],
          ),
        );
      },
    ),
  );
}
