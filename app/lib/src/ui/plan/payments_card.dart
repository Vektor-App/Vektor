import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/name_key.dart';
import '../../local/time_zone.dart';
import '../../local/user_data.dart';
import '../accounts/account_form_screen.dart';
import '../app_card.dart';
import '../day_text.dart';
import '../entry.dart';
import '../feed/feed_builder.dart';
import '../money_text.dart';
import '../payment/payment_text.dart';
import '../theme.dart';
import '../whole_words.dart';
import 'change_scope.dart';
import 'one_off_screen.dart';
import 'payment_form_screen.dart';
import 'plan_item_name.dart';
import 'plan_item_text.dart';

/// The mandatory payments of the plan (UC-4).
class PaymentsCard extends StatelessWidget {
  const PaymentsCard({
    required this.data,
    required this.currency,
    required this.timeZone,
    required this.items,
    required this.shown,
    super.key,
  });

  final UserData data;

  /// The primary one.
  final Currency currency;

  /// Of the user.
  final String timeZone;

  /// Of every kind.
  final List<PlanItem> items;
  final FeedData shown;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final ThemeData(:colorScheme, :textTheme) = Theme.of(context);
    final today = dayOf(shown.now);
    final hasAccounts = shown.planAccounts.isNotEmpty;
    void open(Widget screen) =>
        Navigator.of(context)
            .push(MaterialPageRoute<void>(builder: (_) => screen));
    void openForm(LocalDate from, [PlanItem? item, String name = '']) {
      final days = item == null || item.deletedFrom != null
          ? const <LocalDate>[]
          : _unpaidDays(item.id);
      Widget form([Scope? scope]) => PaymentFormScreen(
        data: data,
        currency: currency,
        accounts: shown.planAccounts,
        today: today,
        feed: shown.feed,
        from: from,
        item: item,
        scope: scope,
      );

      open(
        days.isEmpty
            ? form()
            : ChangeScope(
                title: name,
                once: [
                  for (final day in days)
                    (
                      label: days.length == 1
                          ? texts.oneOffPeriodOnly
                          : texts.scopeOnly(
                              dayText(context, day, today: today),
                            ),
                      form: (scope) => OneOffScreen(
                        data: data,
                        currency: currency,
                        timeZone: timeZone,
                        itemId: item!.id,
                        occurrence: day,
                        scope: scope,
                      ),
                    ),
                ],
                plan: (label: texts.inPlan, form: form),
              ),
      );
    }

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
                      payment.name,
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

  /// Of the payment [itemId] in the open period.
  List<LocalDate> _unpaidDays(String itemId) => [
    if (shown.feed case final feed?)
      for (final payment in feed.current.payments)
        if (payment.itemId == itemId &&
            payment.mark == PaymentMark.unpaid &&
            !isOfNextPeriod(payment, feed))
          payment.occurrence,
  ];

  /// With what is in force on [today], or planned first. By name.
  List<(PlanItem, MandatoryPayment)> _payments(LocalDate today) => [
    for (final item in items)
      if (item.contentFrom(today).firstOrNull case final MandatoryPayment data)
        (item, data),
  ]..sort((a, b) => nameKey(a.$2.name).compareTo(nameKey(b.$2.name)));
}
