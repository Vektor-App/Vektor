import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/debt.dart';
import '../../local/time_zone.dart';
import '../../local/user_data.dart';
import '../app_card.dart';
import '../day_text.dart';
import '../debts/counterparty_screen.dart';
import '../debts/debt_text.dart';
import '../entry.dart';
import '../money_text.dart';
import '../payment/payment_screen.dart';
import '../plan/one_off_screen.dart';
import '../plan/one_offs.dart';
import '../plan/plan_item_name.dart';
import '../reserve/reserve_screen.dart';
import '../savings/pot_screen.dart';
import '../savings/savings_text.dart';
import '../screen_layout.dart';
import '../sun_block.dart';
import '../theme.dart';
import '../tone.dart';
import '../warning_block.dart';
import 'can_spend.dart';
import 'feed_builder.dart';
import 'feed_notes.dart';

/// What "can spend" is made of (UC-8).
class BreakdownScreen extends StatelessWidget {
  const BreakdownScreen({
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
  Widget build(BuildContext context) => StreamBuilder(
    stream: data.settings,
    builder: (context, settings) =>
        _build(context, hasDebts: settings.data?.hasDebts ?? false),
  );

  Widget _build(BuildContext context, {required bool hasDebts}) {
    final texts = AppLocalizations.of(context);

    return StreamBuilder(
      stream: data.planItems,
      builder: (_, planItems) => StreamBuilder(
        stream: data.counterparties,
        builder: (_, people) => OneOffBuilder(
          data: data,
          builder: (_, oneOffs) => FeedDataBuilder(
            data: data,
            timeZone: timeZone,
            builder: (context, shown) {
              if (shown == null) {
                return ScreenLayout(
                  header: BackHeader(title: texts.feedMadeOf),
                  children: [AppCard(child: Text(texts.devicesLoading))],
                );
              }

              final feed = shown.feed;
              final offline = shown.offlineSince == null
                  ? null
                  : OfflineMark(shown: shown);
              if (feed == null) {
                return ScreenLayout(
                  header: BackHeader(title: texts.feedMadeOf),
                  children: [
                    ?offline,
                    NoFeedBlock(
                      isUnreadable: shown.isUnreadable,
                      data: data,
                      currency: currency,
                      timeZone: timeZone,
                    ),
                  ],
                );
              }

              final today = dayOf(shown.now);
              final canSpend = feed.canSpend;
              final payout = canSpend.nextExpectedPayout;
              final day = PayoutDay.of(canSpend, today);
              final payoutText = payout == null
                  ? ''
                  : dayText(context, payout, today: today);

              return ScreenLayout(
                header: BackHeader(
                  title: texts.feedMadeOf,
                  subtitle: switch (day) {
                    PayoutDay.none => null,
                    PayoutDay.ahead =>
                      (feed.current.kind == PeriodKind.initial
                          ? texts.breakdownPerDayInitial
                          : texts.breakdownPerDay)(
                        moneyText(context, canSpend.perDay(today)!),
                        today.daysUntil(payout!),
                      ),
                    PayoutDay.today => texts.feedPayoutToday,
                    PayoutDay.delayed => texts.breakdownDelayed(payoutText),
                  },
                ),
                children: [
                  ?offline,
                  _Total(
                    canSpend: canSpend,
                    label: day == PayoutDay.none
                        ? texts.feedCanSpend
                        : texts.breakdownUntilPayout,
                    isProvisional: feed.provisional,
                    today: today,
                    balanceAsOf: shown.balanceAsOf,
                  ),
                  AppCard(
                    hasRows: true,
                    child: _Terms(
                      feed: feed,
                      names: {
                        for (final account in shown.accounts)
                          account.id: account.name,
                      },
                      people: {
                        for (final Counterparty(:id, :name)
                            in people.data ?? const <Counterparty>[])
                          id: name,
                      },
                      plan: planItems.data ?? const [],
                      oneOffs: oneOffs,
                      onEvent: (itemId, occurrence) =>
                          Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => OneOffScreen(
                                data: data,
                                currency: currency,
                                timeZone: timeZone,
                                itemId: itemId,
                                occurrence: occurrence,
                              ),
                            ),
                          ),
                      onPayment: (itemId, occurrence) =>
                          Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => PaymentScreen(
                                data: data,
                                currency: currency,
                                timeZone: timeZone,
                                itemId: itemId,
                                occurrence: occurrence,
                              ),
                            ),
                          ),
                      onReserve: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => ReserveScreen(
                            data: data,
                            currency: currency,
                            timeZone: timeZone,
                          ),
                        ),
                      ),
                      onPot: (itemId) => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => PotScreen(
                            data: data,
                            currency: currency,
                            timeZone: timeZone,
                            itemId: itemId,
                          ),
                        ),
                      ),
                      onPerson: (id) => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => CounterpartyScreen(
                            data: data,
                            currency: currency,
                            timeZone: timeZone,
                            id: id,
                          ),
                        ),
                      ),
                      today: today,
                    ),
                  ),
                  if (day == PayoutDay.delayed)
                    WarningBlock(
                      tone: Tone.info,
                      icon: Icons.flag_outlined,
                      title: texts.breakdownNextPeriod(payoutText),
                      text: texts.breakdownNextPeriodText,
                    )
                  else if (day != PayoutDay.none || hasDebts)
                    WarningBlock(
                      tone: Tone.info,
                      icon: Icons.shield_outlined,
                      title: texts.breakdownNotCounted,
                      text: day == PayoutDay.none
                          ? texts.breakdownNotCountedNoIncome
                          : hasDebts
                          ? texts.breakdownNotCountedText
                          : texts.breakdownNotCountedPayout,
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _Total extends StatelessWidget {
  const _Total({
    required this.canSpend,
    required this.label,
    required this.isProvisional,
    required this.today,
    required this.balanceAsOf,
  });

  final CanSpendView canSpend;
  final String label;
  final bool isProvisional;
  final LocalDate today;
  final LocalDate? balanceAsOf;

  @override
  Widget build(BuildContext context) => SunBlock(
    isNegative: canSpend.untilPayout.isNegative,
    child: Builder(
      builder: (context) {
        final textTheme = Theme.of(context).textTheme;

        return MergeSemantics(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(label, style: textTheme.bodyLarge),
              if (balanceAsOf case final asOf?)
                OldBalanceMark(asOf: asOf, today: today),
              if (isProvisional) const ProvisionalMark(),
              MainNumber(
                amount: canSpend.untilPayout,
                style: textTheme.displayMedium,
              ),
            ],
          ),
        );
      },
    ),
  );
}

class _Terms extends StatelessWidget {
  const _Terms({
    required this.feed,
    required this.names,
    required this.people,
    required this.plan,
    required this.oneOffs,
    required this.today,
    required this.onEvent,
    required this.onPayment,
    required this.onReserve,
    required this.onPot,
    required this.onPerson,
  });

  final FeedView feed;

  /// Of the accounts by their ids.
  final Map<String, String> names;

  /// The names of the people outside the app by their ids.
  final Map<String, String> people;
  final List<PlanItem> plan;

  /// Null until they are read.
  final OneOffs? oneOffs;
  final LocalDate today;

  /// Changes an event of this period.
  final void Function(String itemId, LocalDate occurrence) onEvent;

  /// Opens a payment.
  final void Function(String itemId, LocalDate occurrence) onPayment;
  final VoidCallback onReserve;

  /// Opens a goal or the cushion.
  final ValueChanged<String> onPot;

  /// Opens the debts with a person.
  final ValueChanged<String> onPerson;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final ThemeData(:colorScheme, :textTheme) = Theme.of(context);
    final itemStyle = textTheme.bodyMedium!.copyWith(
      color: colorScheme.onSurfaceVariant,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpace.inline,
      children: [
        for (final (index, CanSpendTerm(:kind, :amount, :items))
            in feed.canSpend.terms.indexed) ...[
          if (index > 0)
            const _Row(child: Divider(height: AppSpace.cardPadding)),
          _Row(
            child: AmountLine(
              label: termText(texts, kind),
              amount: amount,
              style: textTheme.titleMedium!,
              amountStyle:
                  kind == CanSpendTermKind.balances && !amount.isNegative
                  ? textTheme.titleMedium?.copyWith(
                      color: AppColors.of(context).ok,
                    )
                  : null,
            ),
          ),
          for (final item in items) ?_item(context, kind, item, itemStyle),
        ],
        if (_left(context) case final left when left.isNotEmpty) ...[
          const _Row(child: Divider(height: AppSpace.cardPadding)),
          _Row(
            child: Text(
              texts.breakdownNotSubtracted,
              style: textTheme.titleMedium,
            ),
          ),
          ...left,
        ],
      ],
    );
  }

  /// The contributions that are skipped in this period, and the events that are
  /// skipped or moved to a later one.
  List<Widget> _left(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final oneOffs = this.oneOffs;
    if (oneOffs == null) return const [];

    final payout = feed.canSpend.nextExpectedPayout;
    Widget entry(String name, ItemRef ref, Money planned, VoidCallback onTap) =>
        Entry(
          title: name,
          text: oneOffText(context, oneOffs, ref, planned, today: today),
          onTap: onTap,
        );

    return [
      for (final ref in oneOffs.changed)
        if (ref.occurrence case final occurrence?) ...[
          if (eventOn(plan, ref.itemId, occurrence) case final event?)
            if (oneOffs.changeOf(ref)?.change is Skip ||
                payout != null && oneOffs.dayOf(ref).compareTo(payout) >= 0)
              entry(
                event.name,
                ref,
                event.amount,
                () => onEvent(ref.itemId, occurrence),
              ),
        ] else
          for (final view in feed.savings)
            if (view.itemId == ref.itemId && view.contribution.minor == 0)
              entry(
                potName(texts, plan, view.itemId),
                ref,
                view.planned ?? view.contribution,
                () => onPot(view.itemId),
              ),
    ];
  }

  /// Null when the line of the term says it all.
  Widget? _item(
    BuildContext context,
    CanSpendTermKind kind,
    CanSpendItem item,
    TextStyle style,
  ) {
    final texts = AppLocalizations.of(context);
    final CanSpendItem(:id, :amount, :occurrence, :planned, :spent) = item;
    final hasSpent = planned != null && spent != null && spent.minor != 0;
    final size = moneyText(context, Money(0, amount.currency) - amount);

    switch (kind) {
      case CanSpendTermKind.balances:
        return _Row(
          child: AmountLine(
            label: names[id] ?? '',
            amount: amount,
            style: style,
          ),
        );
      case CanSpendTermKind.payments:
        return Entry(
          title: paymentOn(plan, id, occurrence!)?.name ?? texts.paymentKind,
          text: dayText(context, occurrence, today: today),
          value: size,
          onTap: _canMark(id, occurrence)
              ? () => onPayment(id, occurrence)
              : null,
        );
      case CanSpendTermKind.events:
        final event = eventOn(plan, id, occurrence!);
        final day = eventDayText(
          context,
          oneOffs,
          ItemRef(id, occurrence),
          event,
          today: today,
        );

        return Entry(
          title: event?.name ?? texts.eventKind,
          text: hasSpent
              ? texts.breakdownSpentOf(
                  day,
                  moneyText(context, spent),
                  moneyText(context, planned),
                )
              : day,
          value: size,
          onTap: () => onEvent(id, occurrence),
        );
      case CanSpendTermKind.reserve:
        return Entry(
          title: texts.breakdownOn(names[id] ?? texts.transactionNoAccount),
          onTap: onReserve,
        );
      case CanSpendTermKind.contributions:
        return Entry(
          title: potName(texts, plan, id),
          // A goal that needs less than its contribution has other numbers.
          text:
              hasSpent && planned - spent == Money(0, amount.currency) - amount
              ? texts.breakdownSetAside(
                  moneyText(context, spent),
                  moneyText(context, planned),
                )
              : null,
          value: size,
          onTap: () => onPot(id),
        );
      case CanSpendTermKind.line:
        return hasSpent
            ? _Row(
                child: Text(
                  texts.breakdownLine(
                    moneyText(context, planned),
                    moneyText(context, spent),
                  ),
                  style: style,
                ),
              )
            : null;
      case CanSpendTermKind.debts:
        return Entry(
          title: people[id] ?? texts.debts,
          text: dueText(context, occurrence, isMine: true, today: today),
          value: size,
          onTap: () => onPerson(id),
        );
    }
  }

  /// An older server does not say it.
  bool _canMark(String itemId, LocalDate occurrence) =>
      feed.current.payments.any(
        (payment) =>
            payment.itemId == itemId && payment.occurrence == occurrence,
      );
}

/// In line with the payments, which can be pressed.
class _Row extends StatelessWidget {
  const _Row({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: AppCard.rowPadding),
    child: child,
  );
}
