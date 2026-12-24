import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../app_card.dart';
import '../day_text.dart';
import '../entry.dart';
import '../money_text.dart';
import '../plan/plan_item_name.dart';
import '../theme.dart';
import '../whole_words.dart';
import 'payment_text.dart';

/// The payments that can be marked now, whatever their mark (UC-4.3).
class PeriodPayments extends StatelessWidget {
  const PeriodPayments({
    required this.feed,
    required this.items,
    required this.today,
    required this.onOpen,
    super.key,
  });

  final FeedView feed;

  /// Of the plan.
  final List<PlanItem> items;

  /// Of the user.
  final LocalDate today;
  final ValueChanged<PaymentView> onOpen;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);

    return AppCard(
      hasRows: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpace.inline,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppCard.rowPadding),
            child: Semantics(
              header: true,
              child: WholeWords(
                feed.canSpend.nextExpectedPayout == null
                    ? texts.paymentsMonth
                    : texts.paymentsNow,
                style: Theme.of(context).textTheme.titleMedium!,
              ),
            ),
          ),
          for (final payment in feed.current.payments)
            Entry(
              title:
                  paymentOn(items, payment.itemId, payment.occurrence)?.name ??
                  texts.paymentKind,
              value: moneyText(context, payment.amount),
              text: texts.paymentLine(
                dayText(context, payment.occurrence, today: today),
                paymentStateText(
                  texts,
                  payment.mark,
                  isAhead: isOfNextPeriod(payment, feed),
                ),
              ),
              onTap: () => onOpen(payment),
            ),
        ],
      ),
    );
  }
}
