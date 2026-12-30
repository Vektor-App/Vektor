import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/account.dart';
import '../../local/account_transaction.dart';
import '../../local/period.dart';
import '../../local/reserve_entry.dart';
import '../../local/time_zone.dart';
import '../../local/user_data.dart';
import '../app_card.dart';
import '../day_text.dart';
import '../empty_state.dart';
import '../entry.dart';
import '../feed/can_spend.dart';
import '../feed/feed_builder.dart';
import '../feed/feed_notes.dart';
import '../history/history_road.dart';
import '../history/transaction_text.dart';
import '../money_text.dart';
import '../plan/plan_item_name.dart';
import '../screen_layout.dart';
import '../sun_block.dart';
import '../theme.dart';
import '../whole_words.dart';
import 'reserve_account_screen.dart';

/// The contingency reserve: what is in it, what this period has taken and how it
/// came to that (UC-5).
class ReserveScreen extends StatelessWidget {
  const ReserveScreen({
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

    return FeedDataBuilder(
      data: data,
      timeZone: timeZone,
      builder: (context, shown) {
        final header = BackHeader(
          title: texts.breakdownReserve,
          subtitle: texts.payoutLine,
        );
        if (shown == null) {
          return ScreenLayout(
            header: header,
            children: [AppCard(child: Text(texts.devicesLoading))],
          );
        }

        final feed = shown.feed;
        final reserve = feed?.current.reserve;
        final offline = shown.offlineSince == null
            ? null
            : OfflineMark(shown: shown);

        return ScreenLayout(
          header: header,
          children: [
            ?offline,
            if (feed == null)
              NoFeedBlock(
                isUnreadable: shown.isUnreadable,
                data: data,
                currency: currency,
                timeZone: timeZone,
              )
            else if (reserve == null)
              const _Empty()
            else ...[
              _Amount(reserve: reserve, accounts: shown.accounts),
              _Line(reserve: reserve),
              if (reserve.expenses.isNotEmpty)
                _Expenses(data: data, reserve: reserve, shown: shown),
              _History(
                data: data,
                reserve: reserve,
                shown: shown,
                timeZone: timeZone,
              ),
              _ChangeAccount(data: data, reserve: reserve, shown: shown),
            ],
          ],
        );
      },
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty();

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);

    return EmptyState(title: texts.reserveEmpty, text: texts.reserveEmptyText);
  }
}

class _Amount extends StatelessWidget {
  const _Amount({required this.reserve, required this.accounts});

  final ReserveView reserve;
  final List<Account> accounts;

  @override
  Widget build(BuildContext context) => SunBlock(
    child: Builder(
      builder: (context) {
        final texts = AppLocalizations.of(context);
        final textTheme = Theme.of(context).textTheme;
        final account = accounts
            .where((account) => account.id == reserve.accountId)
            .firstOrNull;

        return MergeSemantics(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(texts.reserveIn, style: textTheme.titleMedium),
              MainNumber(
                amount: reserve.amount,
                style: textTheme.displayMedium,
              ),
              if (account != null)
                Text(
                  texts.reserveOn(account.name),
                  style: textTheme.bodyMedium,
                ),
            ],
          ),
        );
      },
    ),
  );
}

class _Line extends StatelessWidget {
  const _Line({required this.reserve});

  final ReserveView reserve;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final style = Theme.of(context).textTheme.bodyLarge!;
    final line = reserve.line;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpace.betweenCards,
        children: line == null
            ? [
                WholeWords(texts.payoutLine, style: style),
                Text(texts.reserveLineLater),
              ]
            : [
                AmountLine(
                  label: texts.reserveLine,
                  amount: line,
                  style: style,
                ),
                AmountLine(
                  label: texts.reserveLeft,
                  amount: reserve.lineLeft,
                  style: style,
                ),
              ],
      ),
    );
  }
}

/// What each expense was covered from (AC-61, AC-188).
class _Expenses extends StatelessWidget {
  const _Expenses({
    required this.data,
    required this.reserve,
    required this.shown,
  });

  final UserData data;
  final ReserveView reserve;
  final FeedData shown;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);

    return StreamBuilder(
      stream: data.transactions,
      builder: (context, transactions) => AppCard(
        hasRows: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSpace.inline,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppCard.rowPadding,
              ),
              child: Semantics(
                header: true,
                child: WholeWords(
                  texts.reserveExpenses,
                  style: Theme.of(context).textTheme.titleMedium!,
                ),
              ),
            ),
            for (final expense in reserve.expenses)
              _row(
                context,
                expense,
                transactions.data
                    ?.where((other) => other.id == expense.transactionId)
                    .firstOrNull,
              ),
          ],
        ),
      ),
    );
  }

  /// This device may not have the [transaction] yet.
  Widget _row(
    BuildContext context,
    CoveredExpense expense,
    AccountTransaction? transaction,
  ) {
    final texts = AppLocalizations.of(context);
    final CoveredExpense(:byLine, :byReserve) = expense;
    final amount = transaction == null
        ? null
        : Money(transaction.minor, byLine.currency);
    final rest = amount == null
        ? null
        : Money(0, amount.currency) - amount - byLine - byReserve;

    return Entry(
      title: transaction == null
          ? texts.entryExpense
          : transactionName(texts, transaction),
      value: amount == null ? null : moneyText(context, amount),
      text: [
        if (transaction != null)
          dayText(context, transaction.occurredOn, today: dayOf(shown.now)),
        if (byLine.minor > 0) texts.reserveByLine(moneyText(context, byLine)),
        if (byReserve.minor > 0)
          texts.reserveByReserve(moneyText(context, byReserve)),
        if (rest != null && rest.minor > 0)
          texts.reserveUncovered(moneyText(context, rest)),
      ].join(', '),
      onTap: null,
    );
  }
}

class _History extends StatelessWidget {
  const _History({
    required this.data,
    required this.reserve,
    required this.shown,
    required this.timeZone,
  });

  final UserData data;
  final ReserveView reserve;
  final FeedData shown;

  /// Of the user.
  final String timeZone;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);

    return StreamBuilder(
      stream: data.periods,
      builder: (_, periods) => StreamBuilder(
        stream: data.reserveEntries,
        builder: (context, entries) {
          final list = entries.data;
          if (list == null) return const SizedBox.shrink();
          if (list.isEmpty) return const _Empty();

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpace.betweenCards,
            children: [
              Padding(
                padding: const EdgeInsets.only(left: 10, top: AppSpace.inline),
                child: Semantics(
                  header: true,
                  child: WholeWords(
                    texts.transactionHistory,
                    style: Theme.of(context).textTheme.titleLarge!,
                  ),
                ),
              ),
              HistoryRoad(
                events: [
                  for (final entry in list)
                    _event(
                      context,
                      entry,
                      periods.data
                          ?.where((period) => period.id == entry.periodId)
                          .firstOrNull,
                    ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }

  RoadEvent _event(BuildContext context, ReserveEntry entry, Period? period) {
    final texts = AppLocalizations.of(context);
    final today = dayOf(shown.now);
    final currency = reserve.amount.currency;
    String text(LocalDate day) => dayText(context, day, today: today);
    String money(int minor) => moneyText(context, Money(minor, currency));

    return RoadEvent(
      title: switch (entry.kind) {
        ReserveEntryKind.replenish => switch (period) {
          Period(:final start, :final end?) => texts.reserveReplenish(
            text(start),
            text(_dayBefore(end)),
          ),
          _ => texts.reserveReplenishOther,
        },
        ReserveEntryKind.consume => texts.reserveConsume,
        ReserveEntryKind.correction => texts.reserveCorrection,
      },
      time: text(dayOf(inTimeZone(entry.at, timeZone))),
      change: (was: money(entry.was), became: money(entry.became)),
      value: '${entry.amount > 0 ? '+' : ''}${money(entry.amount)}',
    );
  }

  static LocalDate _dayBefore(LocalDate day) =>
      dayOf(DateTime.utc(day.year, day.month, day.day - 1));
}

class _ChangeAccount extends StatelessWidget {
  const _ChangeAccount({
    required this.data,
    required this.reserve,
    required this.shown,
  });

  final UserData data;
  final ReserveView reserve;
  final FeedData shown;

  @override
  Widget build(BuildContext context) {
    final today = dayOf(shown.now);
    final accounts = [
      for (final account in shown.planAccounts)
        if (account.type == AccountType.everyday) account,
    ];

    return StreamBuilder(
      stream: data.planItems,
      builder: (context, items) => SecondaryButton(
        label: AppLocalizations.of(context).reserveChange,
        onPressed: items.data == null || accounts.isEmpty
            ? null
            : () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => ReserveAccountScreen(
                    data: data,
                    accounts: accounts,
                    accountId: reserve.accountId,
                    item: planItemOf<ReserveAccount>(items.data!, today),
                    today: today,
                    firstDay: shown.feed?.current.start,
                  ),
                ),
              ),
      ),
    );
  }
}
