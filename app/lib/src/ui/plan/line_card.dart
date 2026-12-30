import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/account.dart';
import '../../local/time_zone.dart';
import '../../local/user_data.dart';
import '../app_card.dart';
import '../entry.dart';
import '../feed/feed_builder.dart';
import '../money_text.dart';
import '../reserve/reserve_screen.dart';
import '../theme.dart';
import '../tone.dart';
import '../warning_block.dart';
import 'hint_block.dart';
import 'change_scope.dart';
import 'one_off_screen.dart';
import 'one_offs.dart';
import 'period_amount_screen.dart';
import 'plan_item_name.dart';

/// The "people and the unexpected" line and the reserve that its rest goes to
/// (UC-5).
class LineCard extends StatelessWidget {
  const LineCard({
    required this.data,
    required this.currency,
    required this.timeZone,
    required this.items,
    required this.shown,
    required this.oneOffs,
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
  final OneOffs oneOffs;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final today = dayOf(shown.now);
    final feed = shown.feed;
    final reserve = feed?.current.reserve;
    final item = planItemOf<PeopleLine>(items, today);
    final planned = item?.contentFrom(today).firstOrNull as PeopleLine?;
    void open(Widget screen) =>
        Navigator.of(context)
            .push(MaterialPageRoute<void>(builder: (_) => screen));
    final now = item?.at(planDay(feed, today)) as PeopleLine?;
    // The initial period has no line.
    final oneOffs = now == null || feed?.current.kind != PeriodKind.regular
        ? null
        : this.oneOffs;
    void openForm({Money? amount}) => openLineForm(
      context,
      data: data,
      currency: currency,
      items: items,
      shown: shown,
      amount: amount,
      // The amount of a hint is one for the plan.
      oneOff: amount != null || oneOffs?.periodId == null
          ? null
          : (scope) => OneOffScreen(
              data: data,
              currency: currency,
              timeZone: timeZone,
              itemId: item!.id,
              scope: scope,
            ),
    );

    return AppCard(
      hasRows: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpace.inline,
        children: [
          Entry(
            title: texts.payoutLine,
            value: planned == null ? null : moneyText(context, planned.amount),
            text: item == null
                ? '${texts.everydayNotSet}\n${texts.lineWhat}'
                : [
                    planItemLines<PeopleLine>(
                      context,
                      item,
                      today,
                      (_) => texts.lineEachText,
                      laterOf: (data) => moneyText(context, data.amount),
                    ),
                    if (oneOffs != null)
                      ?oneOffText(
                        context,
                        oneOffs,
                        ItemRef(item.id),
                        now!.amount,
                        today: today,
                      ),
                  ].join('\n'),
            onTap: openForm,
          ),
          if (reserve != null)
            Entry(
              title: texts.breakdownReserve,
              value: moneyText(context, reserve.amount),
              text: item != null && reserve.line == null
                  ? texts.reserveLineLater
                  : null,
              onTap: () => open(
                ReserveScreen(
                  data: data,
                  currency: currency,
                  timeZone: timeZone,
                ),
              ),
            ),
          if (item == null &&
              (feed?.warnings.any((warning) => warning is LineNotSet) ?? false))
            _padded(
              WarningBlock(
                tone: Tone.warn,
                title: texts.roadOverstated,
                text: texts.lineOverstatedText,
                actions: [
                  TextButton(
                    onPressed: openForm,
                    child: Text(texts.lineSetAmount),
                  ),
                ],
              ),
            ),
          if (feed != null)
            _padded(
              HintBlock(
                hint: feed.hints.line,
                planned: planned?.amount,
                noData: texts.lineNoDataText,
                onUse: (amount) => openForm(amount: amount),
              ),
            ),
        ],
      ),
    );
  }

  Widget _padded(Widget child) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: AppCard.rowPadding),
    child: child,
  );
}

/// The form of the line, with [amount] instead of the one in the plan. [oneOff]
/// changes only the open period, null when it does not have the line.
void openLineForm(
  BuildContext context, {
  required UserData data,
  required Currency currency,
  required List<PlanItem> items,
  required FeedData shown,
  Money? amount,
  Widget Function(Scope scope)? oneOff,
}) {
  final texts = AppLocalizations.of(context);
  final today = dayOf(shown.now);
  final feed = shown.feed;
  final item = planItemOf<PeopleLine>(items, today);
  Widget form([Scope? scope]) => PeriodAmountScreen(
    kind: PeriodAmount.line,
    data: data,
    currency: currency,
    today: today,
    feed: feed,
    from: item == null
        ? today
        : changeFrom(item, feed?.canSpend.nextExpectedPayout, today),
    item: item,
    amount: amount,
    reserve: item == null
        ? _reserveChoice(items, shown.planAccounts, today)
        : null,
    scope: scope,
  );

  Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => oneOff == null
          ? form()
          : ChangeScope(
              title: texts.payoutLine,
              once: [(label: texts.oneOffPeriodOnly, form: oneOff)],
              plan: (label: texts.inPlan, form: form),
            ),
    ),
  );
}

/// The account of the plan, else that of the payouts when it is an everyday one,
/// else the first everyday one.
ReserveChoice _reserveChoice(
  List<PlanItem> items,
  List<Account> accounts,
  LocalDate today,
) {
  final everyday = [
    for (final account in accounts)
      if (account.type == AccountType.everyday) account,
  ];
  final reserve = planItemOf<ReserveAccount>(items, today);
  final schedule = planItemOf<IncomeSchedule>(items, today);
  Account? find(String? id) =>
      everyday.where((account) => account.id == id).firstOrNull;

  final kept = find(
    (reserve?.contentFrom(today).firstOrNull as ReserveAccount?)?.accountId,
  );

  return (
    accounts: everyday,
    account:
        kept ??
        find(
          (schedule?.contentFrom(today).firstOrNull as IncomeSchedule?)
              ?.accountId,
        ) ??
        everyday.firstOrNull,
    isSet: reserve != null,
  );
}
