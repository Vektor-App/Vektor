import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/account_transaction.dart';
import '../../local/user_data.dart';
import '../app_card.dart';
import '../day_text.dart';
import '../entry.dart';
import '../money_text.dart';
import '../payment/payment_expense.dart';
import '../screen_layout.dart';
import '../theme.dart';
import '../whole_words.dart';
import 'closed_periods_screen.dart';
import 'confirm_payout_screen.dart';
import 'confirmed_payout_screen.dart';
import 'payout_text.dart';

/// The payout that can be confirmed now (UC-9.1), in the feed.
class PayoutCard extends StatelessWidget {
  const PayoutCard({
    required this.data,
    required this.currency,
    required this.timeZone,
    required this.expected,
    required this.income,
    required this.today,
    required this.inflow,
    super.key,
  });

  final UserData data;

  /// The primary one.
  final Currency currency;

  /// Of the user.
  final String timeZone;

  /// The day of the payout.
  final LocalDate expected;

  /// Null: it is not known.
  final Corridor? income;
  final LocalDate today;

  /// What looks like the payout.
  final PaymentExpense? inflow;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final ThemeData(:textTheme) = Theme.of(context);
    final days = today.daysUntil(expected);
    final day = dayText(context, expected, today: today);

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpace.betweenCards,
        children: [
          Semantics(
            header: true,
            child: WholeWords(
              inflow == null ? texts.payoutWaits : texts.payoutIsThis,
              style: textTheme.titleLarge!,
            ),
          ),
          ?inflow,
          Text(
            [
              days == 0
                  ? texts.payoutWaitsToday
                  : days < 0
                  ? texts.payoutWaitsSince(day)
                  : texts.payoutWaitsOn(day),
              if (income case final income?)
                '${expectedText(context, income)}.',
              if (inflow == null) texts.payoutWaitsText,
            ].join(' '),
            style: textTheme.bodyMedium,
          ),
          MainButton(
            label: texts.payoutConfirm,
            onPressed: () => _open(context),
          ),
          // Before the payday it can still come.
          if (days <= 0)
            SecondaryButton(
              label: texts.payoutNone,
              onPressed: () => _open(context, isNone: true),
            ),
        ],
      ),
    );
  }

  Future<void> _open(BuildContext context, {bool isNone = false}) =>
      openConfirmPayout(
        context,
        data: data,
        currency: currency,
        timeZone: timeZone,
        expected: expected,
        today: today,
        isNone: isNone,
      );
}

/// Opens the dialog, with the [inflow] that the user has chosen, else with the
/// transaction that looks like the payout.
Future<void> openConfirmPayout(
  BuildContext context, {
  required UserData data,
  required Currency currency,
  required String timeZone,
  required LocalDate expected,
  required LocalDate today,
  bool isNone = false,
  AccountTransaction? inflow,
}) async {
  final feed = (await data.feed.first).view;
  final transactions = await data.transactions.first;
  if (!context.mounted) return;
  // A second quick tap: the screen is open already.
  if (ModalRoute.isCurrentOf(context) == false) return;

  inflow ??= feed == null
      ? null
      : suggestedInflow(feed, expected, transactions);

  final amount = inflow == null
      ? ''
      : moneyInputText(context, Money(inflow.minor, currency));

  await Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => ConfirmPayoutScreen(
        data: data,
        currency: currency,
        timeZone: timeZone,
        expected: expected,
        today: today,
        inflow: inflow,
        amount: amount,
        isNone: isNone,
      ),
    ),
  );
}

/// What the server takes for the payout [expected] on that day. Null also when
/// this device does not have it.
AccountTransaction? suggestedInflow(
  FeedView feed,
  LocalDate expected,
  List<AccountTransaction> transactions,
) {
  final id = feed.suggestions
      .whereType<PayoutToConfirm>()
      .where((suggestion) => suggestion.expectedDate == expected)
      .firstOrNull
      ?.transactionId;

  return id == null
      ? null
      : transactions.where((transaction) => transaction.id == id).firstOrNull;
}

/// The ways to the payout of this period and to the closed ones. Nothing until
/// there are such.
class PeriodLinks extends StatelessWidget {
  const PeriodLinks({
    required this.data,
    required this.currency,
    required this.timeZone,
    required this.today,
    required this.allocation,
    super.key,
  });

  final UserData data;
  final Currency currency;
  final String timeZone;
  final LocalDate today;

  /// Of the current period.
  final AllocationView? allocation;

  @override
  Widget build(BuildContext context) => StreamBuilder(
    stream: data.periods,
    builder: (_, periods) => StreamBuilder(
      stream: data.payouts,
      builder: (context, payouts) {
        final texts = AppLocalizations.of(context);
        final open = periods.data
            ?.where((period) => period.end == null)
            .firstOrNull;
        final payout = payouts.data
            ?.where((payout) => payout.id == open?.payoutId)
            .firstOrNull;
        final hasClosed = periods.data?.any((period) => period.end != null);
        if (payout == null && hasClosed != true) return const SizedBox.shrink();

        void show(Widget screen) =>
            Navigator.of(context)
                .push(MaterialPageRoute<void>(builder: (_) => screen));

        return AppCard(
          hasRows: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (payout != null)
                Entry(
                  title: texts.payoutOn(
                    dayText(context, payout.actual, today: today),
                  ),
                  value: moneyText(context, Money(payout.amount, currency)),
                  text: switch (allocation?.free) {
                    null => null,
                    final free when free.isNegative => texts.payoutShort(
                      missingText(context, free),
                    ),
                    final free when free.minor > 0 => texts.payoutLeft(
                      moneyText(context, free),
                    ),
                    _ => texts.payoutFits,
                  },
                  onTap: () => show(
                    ConfirmedPayoutScreen(
                      data: data,
                      currency: currency,
                      timeZone: timeZone,
                    ),
                  ),
                ),
              if (hasClosed ?? false)
                Entry(
                  title: texts.closedPeriods,
                  text: texts.closedPeriodsText,
                  onTap: () => show(
                    ClosedPeriodsScreen(
                      data: data,
                      currency: currency,
                      timeZone: timeZone,
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    ),
  );
}
