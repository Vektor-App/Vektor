import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/time_zone.dart';
import '../../local/user_data.dart';
import '../accounts/account_form_screen.dart';
import '../app_card.dart';
import '../entry.dart';
import '../feed/feed_builder.dart';
import '../money_text.dart';
import '../theme.dart';
import '../whole_words.dart';
import 'payment_form_screen.dart';
import 'plan_item_name.dart';
import 'plan_item_text.dart';

/// The mandatory payments of the plan (UC-4).
class PaymentsCard extends StatelessWidget {
  const PaymentsCard({
    required this.data,
    required this.currency,
    required this.items,
    required this.shown,
    super.key,
  });

  final UserData data;

  /// The primary one.
  final Currency currency;

  /// Of every kind.
  final List<PlanItem> items;
  final FeedData shown;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final ThemeData(:colorScheme, :textTheme) = Theme.of(context);
    final today = dayOf(shown.now);
    final hasAccounts = shown.accounts.isNotEmpty;
    void open(Widget screen) =>
        Navigator.of(context)
            .push(MaterialPageRoute<void>(builder: (_) => screen));
    void openForm(LocalDate from, [PlanItem? item]) => open(
      PaymentFormScreen(
        data: data,
        currency: currency,
        accounts: shown.accounts,
        today: today,
        feed: shown.feed,
        from: from,
        item: item,
      ),
    );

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
                texts.payoutPayments,
                style: textTheme.titleMedium!,
              ),
            ),
          ),
          for (final (item, payment) in _payments(today))
            Entry(
              title: payment.name,
              value: moneyText(context, payment.amount),
              text: planItemLines<MandatoryPayment>(
                context,
                item,
                today,
                (data) => frequencyText(context, data, today),
                laterOf: (data) => [
                  if (data.name != payment.name) data.name,
                  moneyText(context, data.amount),
                  frequencyText(context, data, today),
                ].join(', '),
              ),
              onTap: hasAccounts
                  ? () => openForm(
                      changeFrom(
                        item,
                        shown.feed?.canSpend.nextExpectedPayout,
                        today,
                      ),
                      item,
                    )
                  : null,
            ),
          if (!hasAccounts)
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppCard.rowPadding,
              ),
              child: Text(
                texts.paymentNoAccount,
                style: textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton(
              onPressed: hasAccounts
                  ? () => openForm(today)
                  : () =>
                        open(AccountFormScreen(data: data, currency: currency)),
              child: Text(hasAccounts ? texts.paymentAdd : texts.addAccount),
            ),
          ),
        ],
      ),
    );
  }

  /// With what is in force on [today], or planned first. By name.
  List<(PlanItem, MandatoryPayment)> _payments(LocalDate today) => [
    for (final item in items)
      if (item.contentFrom(today).firstOrNull case final MandatoryPayment data)
        (item, data),
  ]..sort((a, b) => a.$2.name.toLowerCase().compareTo(b.$2.name.toLowerCase()));
}
