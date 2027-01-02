import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/account_transaction.dart';
import '../../local/item_mark.dart';
import '../../local/period.dart';
import '../../local/reserve_entry.dart';
import '../../local/time_zone.dart';
import '../../local/user_data.dart';
import '../app_card.dart';
import '../card_columns.dart';
import '../day_text.dart';
import '../exchange/exchange_builder.dart';
import '../exchange/exchange_text.dart';
import '../feed/can_spend.dart';
import '../feed/feed_notes.dart';
import '../money_text.dart';
import '../review/review_card.dart' show signedText;
import '../screen_layout.dart';
import '../sun_block.dart';
import '../theme.dart';
import '../whole_words.dart';
import 'allocation_card.dart';
import 'closed_periods_screen.dart';
import 'payout_data_builder.dart';
import 'payout_plan.dart';

/// One closed period: what was planned and what became of it (UC-7). The plan
/// is that of its first day.
class ClosedPeriodScreen extends StatelessWidget {
  const ClosedPeriodScreen({
    required this.data,
    required this.currency,
    required this.timeZone,
    required this.periodId,
    super.key,
  });

  final UserData data;

  /// The primary one.
  final Currency currency;

  /// Of the user.
  final String timeZone;
  final String periodId;

  @override
  Widget build(BuildContext context) => StreamBuilder(
    stream: data.reserveEntries,
    builder: (_, reserve) => PayoutDataBuilder(
      data: data,
      timeZone: timeZone,
      builder: (context, shown) {
        final texts = AppLocalizations.of(context);
        final period = shown?.periods
            .where((period) => period.id == periodId)
            .firstOrNull;
        if (shown == null || period?.end == null) {
          return ScreenLayout(
            header: BackHeader(title: texts.closedPeriods),
            children: [AppCard(child: Text(texts.devicesLoading))],
          );
        }

        return _build(context, shown, period!, [
          for (final entry in reserve.data ?? const <ReserveEntry>[])
            if (entry.periodId == periodId) entry,
        ]);
      },
    ),
  );

  Widget _build(
    BuildContext context,
    PayoutData shown,
    Period period,
    List<ReserveEntry> reserve,
  ) {
    final texts = AppLocalizations.of(context);
    final today = dayOf(shown.shown.now);
    final payout = shown.payouts
        .where((payout) => payout.id == period.payoutId)
        .firstOrNull;
    final fact = _Fact(shown, period, currency);
    final Period(:allocation) = period;
    final days = periodText(context, period, today: today);

    return ScreenLayout(
      header: BackHeader(
        title: payout == null
            ? days
            : texts.payoutOn(dayText(context, payout.actual, today: today)),
        subtitle: payout == null
            ? texts.closedInitial
            : texts.closedUntil(
                dayText(context, dayBefore(period.end!), today: today),
              ),
      ),
      children: [
        if (shown.shown.offlineSince != null) OfflineMark(shown: shown.shown),
        if (payout != null)
          SunBlock(
            child: Builder(
              builder: (context) => MergeSemantics(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      payout.amount == 0
                          ? texts.payoutWasNone
                          : texts.payoutYouReceived,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    MainNumber(
                      amount: Money(payout.amount, currency),
                      style: Theme.of(context).textTheme.displayMedium,
                    ),
                    Text(forecastOfText(context, payout)),
                  ],
                ),
              ),
            ),
          ),
        if (allocation.isNotEmpty) ...[
          AppCard(
            child: _Items(shown: shown, period: period, fact: fact),
          ),
        ],
        CardGroup(
          children: [
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: AppSpace.betweenCards,
                children: [
                  for (final (kind, label, spent) in [
                    (
                      PayoutDeductionKind.everyday,
                      texts.payoutEveryday,
                      fact.everyday,
                    ),
                    (PayoutDeductionKind.line, texts.payoutLine, fact.people),
                  ])
                    _Row(
                      label: label,
                      value: switch (fact.planned(kind)) {
                        null => moneyText(context, spent),
                        final planned => texts.closedOf(
                          moneyText(context, spent),
                          moneyText(context, planned),
                        ),
                      },
                    ),
                  for (final ReserveEntry(:kind, :amount) in reserve)
                    if (kind != ReserveEntryKind.correction)
                      _Row(
                        label: kind == ReserveEntryKind.replenish
                            ? texts.closedToReserve
                            : texts.closedFromReserve,
                        value: signedText(context, Money(amount, currency)),
                      ),
                  Text(
                    texts.closedSpentNote,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            ExchangesDataBuilder(
              data: data,
              timeZone: timeZone,
              builder: (_, exchanges) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: AppSpace.betweenCards,
                children: [
                  if (exchanges != null && exchanges.hasAny(fact.isIn))
                    ExchangesCard(exchanges: exchanges, isIn: fact.isIn),
                  AtMost(
                    width: AtMost.line,
                    child: ButtonNote(
                      '${texts.closedFinal} ${texts.closedNote}',
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// The payments, the events and the contributions with what became of them.
class _Items extends StatelessWidget {
  const _Items({required this.shown, required this.period, required this.fact});

  final PayoutData shown;
  final Period period;
  final _Fact fact;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final ThemeData(:colorScheme, :textTheme) = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpace.betweenCards,
      children: [
        Semantics(
          header: true,
          child: WholeWords(texts.closedHow, style: textTheme.titleLarge!),
        ),
        for (final PayoutDeduction(:kind, :items) in period.allocation)
          if (kind != PayoutDeductionKind.everyday &&
              kind != PayoutDeductionKind.line)
            for (final item in items)
              if (_stateOf(context, kind, item) case (
                :final text,
                :final isDone,
              ))
                MergeSemantics(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      AmountLine(
                        label: allocationItemName(
                          context,
                          shown.items,
                          kind,
                          item,
                        ),
                        amount: Money(item.amount.minor.abs(), fact.currency),
                        style: textTheme.bodyLarge!,
                        amountStyle: textTheme.bodyLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        text,
                        style: textTheme.bodySmall?.copyWith(
                          color: isDone
                              ? AppColors.of(context).ok
                              : colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
      ],
    );
  }

  ({String text, bool isDone}) _stateOf(
    BuildContext context,
    PayoutDeductionKind kind,
    CanSpendItem item,
  ) {
    final texts = AppLocalizations.of(context);
    final CanSpendItem(:id, :occurrence, :amount) = item;

    if (kind == PayoutDeductionKind.contributions) {
      final deposited = fact.depositedTo(id);

      return deposited.minor <= 0
          ? (text: texts.closedNotSet, isDone: false)
          : deposited.minor < amount.minor.abs()
          ? (
              text: texts.closedSetPart(moneyText(context, deposited)),
              isDone: false,
            )
          : (text: texts.closedSet, isDone: true);
    }

    final spent = fact.spentOn(id);
    if (kind == PayoutDeductionKind.events && spent.minor > 0) {
      return (text: texts.closedSpent(moneyText(context, spent)), isDone: true);
    }

    final mark = shown.marks
        .where(
          (mark) =>
              mark.item == ItemRef(id, occurrence) &&
              (mark.periodId == period.id || mark.carriedTo == period.id),
        )
        .firstOrNull;

    return switch (mark?.kind) {
      // It has gone on to the next period, what became of it there is on that
      // page.
      _ when mark?.periodId == period.id && mark?.carriedTo != null => (
        text: texts.closedCarried,
        isDone: false,
      ),
      ItemMarkKind.paid => (text: texts.closedPaid, isDone: true),
      ItemMarkKind.outside => (
        text: kind == PayoutDeductionKind.events
            ? texts.closedHappened
            : texts.closedOutside,
        isDone: true,
      ),
      ItemMarkKind.skipped => (text: texts.closedSkipped, isDone: false),
      ItemMarkKind.carried => (text: texts.closedCarried, isDone: false),
      ItemMarkKind.notMarked ||
      null => (text: texts.closedNotMarked, isDone: false),
    };
  }
}

/// What the transactions of the period say.
class _Fact {
  _Fact(this._shown, this._period, this.currency);

  final PayoutData _shown;
  final Period _period;
  final Currency currency;

  bool isIn(LocalDate day) =>
      day.compareTo(_period.start) >= 0 && day.compareTo(_period.end!) < 0;

  late final Money _zero = Money(0, currency);

  late final List<AccountTransaction> _transactions = [
    for (final transaction in _shown.transactions)
      if (isIn(transaction.occurredOn)) transaction,
  ];

  late final Map<SavingsTarget, Money> _deposits = depositsOf(
    _shown.transfers,
    {for (final side in _shown.transactions) side.id: side},
    _zero,
    isIn,
  );

  late final Money everyday = everydayOf(
    _transactions,
    _shown.shown.accounts,
    _zero,
  );

  late final Money people = peopleOf(_transactions, _zero);

  Money spentOn(String eventId) => spentOf(
    _transactions.where(
      (transaction) => switch (transaction.assignment) {
        EventSpend(:final itemId) => itemId == eventId,
        _ => false,
      },
    ),
    _zero,
  );

  /// To the goal [itemId]; any other item of the savings is the cushion.
  Money depositedTo(String itemId) {
    final isGoal = _shown.items.any(
      (item) =>
          item.id == itemId &&
          item.versions.any((version) => version.data is Goal),
    );

    return _deposits[isGoal
            ? SavingsTarget.goal(itemId)
            : SavingsTarget.cushion] ??
        _zero;
  }

  /// Null when it was not in the plan.
  Money? planned(PayoutDeductionKind kind) => [
    for (final group in _period.allocation)
      if (group.kind == kind) Money(group.amount.minor.abs(), currency),
  ].firstOrNull;
}

class _Row extends StatelessWidget {
  const _Row({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.bodyLarge!;

    return EndLine(
      label: label,
      style: style,
      end: WholeWords(
        value,
        style: style.copyWith(fontWeight: FontWeight.w700),
      ),
    );
  }
}
