import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/time_zone.dart';
import '../feed/can_spend.dart';
import '../money_text.dart';
import '../sun_block.dart';
import 'plan_item_name.dart';
import 'plan_item_text.dart';

/// What each payout has to cover, whatever its month: the payments of every
/// period, the everyday spending and the "people and the unexpected" line.
class PlanTotal extends StatelessWidget {
  const PlanTotal._(
    this._total,
    this._hasOtherPayments,
    this._hasEvents,
    this._income,
  );

  /// Of the payout on [day]. Null when there is nothing to add up: a single
  /// amount has its own line.
  static PlanTotal? of(List<PlanItem> items, LocalDate day) {
    final active = items.where((item) => !item.isArchived);
    final now = [for (final item in active) ?item.at(day)];
    final amounts = [
      for (final item in active) ?_paymentAfter(item, day)?.amount,
      for (final data in now)
        ?switch (data) {
          EverydaySpending(:final amount) ||
          PeopleLine(:final amount) => amount,
          _ => null,
        },
    ];
    if (amounts.length < 2) return null;

    return PlanTotal._(
      amounts.reduce((sum, amount) => sum + amount),
      now.any(
        (data) =>
            data is MandatoryPayment &&
            data.frequency is! EveryPeriod &&
            (data.to == null || data.to!.compareTo(day) >= 0),
      ),
      now.any((data) => data is YearlyEvent),
      planItemOf<ExpectedIncome>(items, day)?.at(day) as ExpectedIncome?,
    );
  }

  /// The payment of every period in the period that begins on [payout], as it is
  /// on its own day: that is how the server counts it.
  static MandatoryPayment? _paymentAfter(PlanItem item, LocalDate payout) {
    final end = inNextMonth(payout, payout.day);
    var date = payout;

    while (date.compareTo(end) < 0) {
      if (item.at(date) case final MandatoryPayment payment
          when payment._isOn(date)) {
        return payment;
      }

      date = dayOf(DateTime.utc(date.year, date.month, date.day + 1));
    }

    return null;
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

extension on MandatoryPayment {
  bool _isOn(LocalDate date) {
    final lastDay = DateTime.utc(date.year, date.month + 1, 0).day;

    return switch (frequency) {
      EveryPeriod(:final day) =>
        date.day == (day < lastDay ? day : lastDay) &&
            (from == null || date.compareTo(from!) >= 0) &&
            (to == null || date.compareTo(to!) <= 0),
      _ => false,
    };
  }
}
