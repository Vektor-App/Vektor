import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/account.dart';
import '../../local/time_zone.dart';
import '../../local/user_data.dart';
import '../app_card.dart';
import '../day_text.dart';
import '../empty_state.dart';
import '../entry.dart';
import '../feed/feed_builder.dart';
import '../money_text.dart';
import '../section.dart';
import '../theme.dart';
import 'income_screen.dart';
import 'payout_setup_screen.dart';
import 'plan_item_name.dart';
import 'schedule_screen.dart';

/// The payouts. The rest of the plan comes with its phases.
class PlanSection extends StatelessWidget {
  const PlanSection({
    required this.data,
    required this.currency,
    required this.timeZone,
    super.key,
  });

  final UserData data;

  /// The primary one.
  final Currency currency;

  /// Of the user.
  final String timeZone;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);

    return StreamBuilder(
      stream: data.planItems,
      builder: (_, planItems) => FeedDataBuilder(
        data: data,
        timeZone: timeZone,
        builder: (context, shown) {
          final items = planItems.data;
          if (shown == null || items == null) return Section(title: texts.plan);

          final today = dayOf(shown.now);
          final schedule = planItemOf<IncomeSchedule>(items, today);
          final income = planItemOf<ExpectedIncome>(items, today);

          return Section(
            title: texts.plan,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSpace.betweenCards,
              children: [
                if (schedule == null || income == null)
                  EmptyState(
                    title: texts.planStart,
                    text: texts.planStartText,
                    action: (
                      label: texts.payoutsSetUp,
                      onPressed: () => _open(
                        context,
                        PayoutSetupScreen(
                          data: data,
                          currency: currency,
                          timeZone: timeZone,
                        ),
                      ),
                    ),
                  ),
                if (schedule != null || income != null)
                  AppCard(
                    hasRows: true,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: AppSpace.inline,
                      children: [
                        if (schedule != null)
                          _schedule(context, schedule, shown, today),
                        if (income != null)
                          _income(context, income, shown, today),
                      ],
                    ),
                  ),
                EmptyState(title: texts.planSoon, text: texts.planSoonText),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _schedule(
    BuildContext context,
    PlanItem item,
    FeedData shown,
    LocalDate today,
  ) {
    final texts = AppLocalizations.of(context);
    final accounts = shown.accounts;
    final now =
        (item.at(today) ?? item.contentFrom(today).first) as IncomeSchedule;

    return Entry(
      title: texts.payoutDay,
      text: _lines(
        context,
        item,
        today,
        (data) => switch (data) {
          IncomeSchedule(:final day, :final accountId) => [
            texts.payoutDayOf('$day'),
            ?_nameOf(accounts, accountId),
          ].join(', '),
          _ => '',
        },
      ),
      onTap: accounts.isEmpty
          ? null
          : () => _open(
              context,
              ScheduleScreen(
                data: data,
                itemId: item.id,
                schedule: now,
                accounts: accounts,
                today: today,
                nextPayout: shown.feed?.canSpend.nextExpectedPayout,
              ),
            ),
    );
  }

  Widget _income(
    BuildContext context,
    PlanItem item,
    FeedData shown,
    LocalDate today,
  ) {
    final texts = AppLocalizations.of(context);
    final next = shown.feed?.canSpend.nextExpectedPayout;
    // A late payout still gets the income of today.
    final from = next == null || next.compareTo(today) < 0 ? today : next;
    final income =
        (item.at(from) ?? item.contentFrom(today).first) as ExpectedIncome;

    return Entry(
      title: texts.incomeExpected,
      text: _lines(
        context,
        item,
        today,
        (data) => switch (data) {
          ExpectedIncome(:final usual, :final cautious) => texts.planIncomeOf(
            moneyText(context, usual.amount()),
            moneyText(context, cautious.amount()),
          ),
          _ => '',
        },
      ),
      onTap: () => _open(
        context,
        IncomeScreen(
          data: data,
          currency: currency,
          itemId: item.id,
          income: income,
          today: today,
          firstDay: shown.feed?.current.start,
          from: from,
        ),
      ),
    );
  }

  /// What is in force on [today], and a line for each change planned for later.
  String _lines(
    BuildContext context,
    PlanItem item,
    LocalDate today,
    String Function(PlanItemData data) textOf,
  ) {
    final texts = AppLocalizations.of(context);

    return [
      if (item.at(today) case final data?) textOf(data),
      for (final PlanVersion(:effectiveFrom, :data) in item.versions)
        if (data != null && effectiveFrom.compareTo(today) > 0)
          texts.planLater(
            dayText(context, effectiveFrom, today: today),
            textOf(data),
          ),
    ].join('\n');
  }
}

String? _nameOf(List<Account> accounts, String id) =>
    accounts.where((account) => account.id == id).firstOrNull?.name;

void _open(BuildContext context, Widget screen) =>
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen));
