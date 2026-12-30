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
import '../payment/payment_screen.dart';
import '../payment/period_payments.dart';
import '../read_whole.dart';
import '../savings/priorities_screen.dart';
import '../section.dart';
import '../theme.dart';
import 'events_card.dart';
import 'everyday_card.dart';
import 'income_screen.dart';
import 'line_card.dart';
import 'one_offs.dart';
import 'payments_card.dart';
import 'payout_setup_screen.dart';
import 'plan_history_screen.dart';
import 'plan_item_name.dart';
import 'plan_total.dart';
import 'schedule_screen.dart';

/// Two columns: each is at least as wide as a phone.
const _twoColumnsFrom =
    2 * Section.width + AppSpace.cardPadding + 2 * AppSpace.screenEdge;

/// The payouts, the payments, the everyday spending, the "people and the
/// unexpected" line and the events. The order of priorities comes with its
/// phase.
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
      builder: (_, planItems) => OneOffBuilder(
        data: data,
        builder: (_, oneOffs) => FeedDataBuilder(
          data: data,
          timeZone: timeZone,
          builder: (context, shown) {
            final items = planItems.data;
            // Without them a form that is opened now would not offer a change for
            // this period only.
            if (shown == null || items == null || oneOffs == null) {
              return Section(title: texts.plan);
            }

            final feed = shown.feed;
            final today = dayOf(shown.now);
            final schedule = planItemOf<IncomeSchedule>(items, today);
            final income = planItemOf<ExpectedIncome>(items, today);

            // The next payout is the first one that a change can still reach.
            final next = feed?.canSpend.nextExpectedPayout;
            final total = PlanTotal.of(
              items,
              next == null || next.compareTo(today) < 0 ? today : next,
            );
            final start = schedule == null || income == null
                ? EmptyState(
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
                  )
                : null;
            final payouts = schedule == null && income == null
                ? null
                : AppCard(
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
                  );
            final payments = [
              if (feed != null && feed.current.payments.isNotEmpty)
                PeriodPayments(
                  feed: feed,
                  items: items,
                  today: today,
                  onOpen: (payment) => _open(
                    context,
                    PaymentScreen(
                      data: data,
                      currency: currency,
                      timeZone: timeZone,
                      itemId: payment.itemId,
                      occurrence: payment.occurrence,
                    ),
                  ),
                ),
              PaymentsCard(
                data: data,
                currency: currency,
                timeZone: timeZone,
                items: items,
                shown: shown,
              ),
            ];
            final amounts = [
              EverydayCard(
                data: data,
                currency: currency,
                timeZone: timeZone,
                item: planItemOf<EverydaySpending>(items, today),
                shown: shown,
                oneOffs: oneOffs,
              ),
              LineCard(
                data: data,
                currency: currency,
                timeZone: timeZone,
                items: items,
                shown: shown,
                oneOffs: oneOffs,
              ),
            ];
            final events = EventsCard(
              data: data,
              currency: currency,
              timeZone: timeZone,
              items: items,
              shown: shown,
              oneOffs: oneOffs,
            );
            final history = _HistoryCard(
              data: data,
              timeZone: timeZone,
              today: today,
            );

            return LayoutBuilder(
              builder: (context, constraints) =>
                  constraints.maxWidth < _twoColumnsFrom
                  ? Section(
                      title: texts.plan,
                      child: _Blocks([
                        const _Note(),
                        ?start,
                        ?total,
                        ?payouts,
                        ...payments,
                        ...amounts,
                        events,
                        history,
                      ]),
                    )
                  : Section(
                      title: texts.plan,
                      maxWidth: _twoColumnsFrom,
                      child: _Blocks([
                        const _Note(),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          spacing: AppSpace.cardPadding,
                          children: [
                            Expanded(
                              child: ReadWhole(
                                child: _Blocks([
                                  ?start,
                                  ?total,
                                  ?payouts,
                                  ...amounts,
                                  history,
                                ]),
                              ),
                            ),
                            Expanded(
                              child: ReadWhole(
                                child: _Blocks([...payments, events]),
                              ),
                            ),
                          ],
                        ),
                      ]),
                    ),
            );
          },
        ),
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
    final accounts = shown.planAccounts;
    final now =
        (item.at(today) ?? item.contentFrom(today).first) as IncomeSchedule;

    return Entry(
      title: texts.payoutDay,
      text: planItemLines<IncomeSchedule>(
        context,
        item,
        today,
        (data) => [
          texts.payoutDayOf('${data.day}'),
          ?_nameOf(accounts, data.accountId),
        ].join(', '),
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

    return Entry(
      title: texts.incomeExpected,
      text: planItemLines<ExpectedIncome>(
        context,
        item,
        today,
        (data) => texts.planIncomeOf(
          moneyText(context, data.usual.amount()),
          moneyText(context, data.cautious.amount()),
        ),
      ),
      onTap: () => _open(
        context,
        IncomeScreen(
          data: data,
          currency: currency,
          item: item,
          today: today,
          firstDay: shown.feed?.current.start,
          from: from,
        ),
      ),
    );
  }
}

String? _nameOf(List<Account> accounts, String id) =>
    accounts.where((account) => account.id == id).firstOrNull?.name;

void _open(BuildContext context, Widget screen) =>
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen));

class _Blocks extends StatelessWidget {
  const _Blocks(this.children);

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: AppSpace.betweenCards,
    children: children,
  );
}

/// In line with the title.
class _Note extends StatelessWidget {
  const _Note();

  @override
  Widget build(BuildContext context) {
    final ThemeData(:colorScheme, :textTheme) = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.only(left: 10),
      child: Text(
        AppLocalizations.of(context).planNote,
        style: textTheme.bodySmall?.copyWith(
          color: colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

/// Opens the order of priorities and the history of the plan. Nothing before the
/// first change.
class _HistoryCard extends StatelessWidget {
  const _HistoryCard({
    required this.data,
    required this.timeZone,
    required this.today,
  });

  final UserData data;

  /// Of the user.
  final String timeZone;
  final LocalDate today;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);

    return StreamBuilder(
      stream: data.planHistory,
      builder: (context, history) => switch (history.data?.firstOrNull) {
        null => const SizedBox.shrink(),
        final last => AppCard(
          hasRows: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpace.inline,
            children: [
              Entry(
                title: texts.priorities,
                text: texts.prioritiesText,
                onTap: () => _open(
                  context,
                  PrioritiesScreen(data: data, timeZone: timeZone),
                ),
              ),
              Entry(
                title: texts.planHistory,
                text: texts.planLastChange(
                  dayText(
                    context,
                    dayOf(inTimeZone(last.madeAt, timeZone)),
                    today: today,
                  ),
                ),
                onTap: () => _open(
                  context,
                  PlanHistoryScreen(data: data, timeZone: timeZone),
                ),
              ),
            ],
          ),
        ),
      },
    );
  }
}
