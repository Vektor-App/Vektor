import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';
import 'package:vektor_sync/vektor_sync.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/account.dart';
import '../../local/account_transaction.dart';
import '../../local/time_zone.dart';
import '../../local/user_data.dart';
import '../accounts/account_form_screen.dart';
import '../accounts/account_list.dart';
import '../app_card.dart';
import '../control.dart';
import '../empty_state.dart';
import '../entry/balance_screen.dart';
import '../entry/entry_screen.dart';
import '../exchange/exchange_builder.dart';
import '../exchange/exchange_text.dart';
import '../history/joined_notes.dart';
import '../history/history_screen.dart';
import '../money_text.dart';
import '../payment/payment_expense.dart';
import '../payment/payment_screen.dart';
import '../payment/suggested_payment.dart';
import '../payout/delayed_payout_screen.dart';
import '../payout/payout_card.dart';
import '../payout/payout_screen.dart';
import '../plan/line_card.dart';
import '../plan/payout_setup_screen.dart';
import '../plan/plan_item_name.dart';
import '../read_whole.dart';
import '../screen_layout.dart';
import '../history/transaction_screen.dart';
import '../savings/by_rule.dart';
import '../savings/pot_screen.dart';
import '../savings/savings_text.dart';
import '../section.dart';
import '../sun_block.dart';
import '../theme.dart';
import '../tone.dart';
import '../warning_block.dart';
import '../whole_words.dart';
import 'balance_text.dart';
import 'breakdown_screen.dart';
import 'can_spend.dart';
import 'can_spend_block.dart';
import 'feed_builder.dart';
import 'feed_notes.dart';
import 'forecast_chart.dart';
import 'payout_road.dart';
import 'refused_record.dart';
import 'refused_records.dart';

/// Two columns: the second one is at least as wide as a phone.
const _twoColumnsFrom =
    2 * Section.width + AppSpace.cardPadding + 2 * AppSpace.screenEdge;

/// The current period: "can spend", the balances and what waits for the user,
/// and the payouts ahead.
class FeedSection extends StatelessWidget {
  const FeedSection({
    required this.data,
    required this.currency,
    required this.timeZone,
    required this.onReview,
    this.captureWarnings = const [],
    super.key,
  });

  final UserData data;

  /// The primary one.
  final Currency currency;

  /// Of the user.
  final String timeZone;

  /// Opens the "review" queue.
  final VoidCallback onReview;

  /// About the notifications that this phone reads.
  final List<Widget> captureWarnings;

  @override
  Widget build(BuildContext context) => StreamBuilder(
    stream: data.planItems,
    builder: (_, planItems) => StreamBuilder(
      stream: data.transactions,
      builder: (_, transactions) => StreamBuilder(
        stream: data.refused,
        builder: (_, refused) => ListenableBuilder(
          listenable: Listenable.merge([
            data.sentAfterLongOffline,
            data.confirmedPayment,
            data.joined,
            data.takenBack,
          ]),
          builder: (context, _) => _buildFeed(
            context,
            refused.data ?? [],
            data.sentAfterLongOffline.value,
            planItems.data ?? [],
            transactions.data ?? [],
          ),
        ),
      ),
    ),
  );

  Widget _buildFeed(
    BuildContext context,
    List<OutboxEntry> entries,
    int sentCount,
    List<PlanItem> items,
    List<AccountTransaction> transactions,
  ) {
    final texts = AppLocalizations.of(context);
    void open(Widget screen) =>
        Navigator.of(context)
            .push(MaterialPageRoute<void>(builder: (_) => screen));
    Future<void> handleAdd() async {
      final account = await data.entryAccount();
      if (account == null || !context.mounted) return;
      // A second quick tap: the screen is open already.
      if (ModalRoute.isCurrentOf(context) == false) return;

      open(
        EntryScreen(
          data: data,
          currency: currency,
          timeZone: timeZone,
          account: account,
        ),
      );
    }

    return FeedDataBuilder(
      data: data,
      timeZone: timeZone,
      builder: (context, shown) {
        if (shown == null) return const Section(child: _Loading());

        final FeedData(
          :accounts,
          :feed,
          :isUnreadable,
          :hasUnsent,
          :balanceAsOf,
          :now,
          :offlineSince,
        ) = shown;
        final offline = offlineSince == null ? null : OfflineMark(shown: shown);
        final sent = sentCount == 0
            ? null
            : Semantics(
                liveRegion: true,
                child: WarningBlock(
                  tone: Tone.ok,
                  title: texts.feedSent(sentCount),
                ),
              );
        final joined = joinedNotes(
          data: data,
          currency: currency,
          timeZone: timeZone,
          accounts: accounts,
          all: transactions,
        );
        RefusedRecord buildRecord(OutboxEntry entry) => RefusedRecord(
          entry: entry,
          accounts: accounts,
          now: now,
          timeZone: timeZone,
          onDiscard: () => data.discard(entry.command.id),
        );
        final toEnterAgain = [
          for (final entry in entries)
            if (!isReviewedElsewhere(entry)) entry,
        ];
        final refused = toEnterAgain.isEmpty
            ? null
            : RefusedRecords(entries: toEnterAgain, buildRecord: buildRecord);
        final reviewed = [
          for (final entry in entries)
            if (isReviewedElsewhere(entry))
              Semantics(liveRegion: true, child: buildRecord(entry)),
        ];

        final addFirst = EmptyState(
          title: accounts.isEmpty
              ? texts.feedNoAccounts
              : texts.feedNoMainAccount,
          text: accounts.isEmpty
              ? texts.feedNoAccountsText
              : texts.feedNoMainAccountText,
          action: (
            label: texts.addAccount,
            onPressed: () =>
                open(AccountFormScreen(data: data, currency: currency)),
          ),
        );

        if (accounts.isEmpty) {
          return Section(
            title: texts.feedEmpty,
            child: _Blocks([?offline, ?refused, ?sent, ...reviewed, addFirst]),
          );
        }

        if (feed == null) {
          return Section(
            title: texts.feed,
            child: _Blocks([
              ?offline,
              ?refused,
              ?sent,
              ?joined,
              ...reviewed,
              if (hasUnsent && !isUnreadable)
                WarningBlock(
                  tone: Tone.info,
                  icon: Icons.check_rounded,
                  title: texts.feedUnsent,
                  text: texts.feedUnsentText,
                ),
              NoFeedBlock(
                isUnreadable: isUnreadable,
                data: data,
                currency: currency,
                timeZone: timeZone,
              ),
            ]),
          );
        }

        final FeedView(:canSpend, :current, :payouts, :provisional) = feed;
        final today = dayOf(now);
        final day = PayoutDay.of(canSpend, today);

        final savings = {for (final view in feed.savings) view.target: view};

        final undone = data.takenBack.value;
        final undoneOf = transactions
            .where((transaction) => transaction.id == undone?.transactionId)
            .firstOrNull;
        final takenBack =
            undone == null ||
                undoneOf == null ||
                feed.warnings.any(
                  (warning) =>
                      warning is SetAsideByRule &&
                      warning.transactionId == undoneOf.id,
                )
            ? null
            : TakenBackBlock(
                data: data,
                byRule: undone,
                transaction: undoneOf,
                onOpen: () => open(
                  TransactionScreen(
                    data: data,
                    currency: currency,
                    timeZone: timeZone,
                    id: undoneOf.id,
                  ),
                ),
              );

        final duplicates =
            feed.warnings
                .whereType<DuplicatesWaiting>()
                .firstOrNull
                ?.reviewItemIds
                .length ??
            0;
        final top = [
          ?offline,
          // What was entered is not in the numbers.
          ?refused,
          CanSpendBlock(
            feed: feed,
            today: today,
            balanceAsOf: balanceAsOf,
            onOpen: () => open(
              BreakdownScreen(
                data: data,
                currency: currency,
                timeZone: timeZone,
              ),
            ),
            onAdd: handleAdd,
          ),
          ...captureWarnings,
          ?sent,
          ?joined,
          ...reviewed,
          ?_payout(context, feed, day, transactions, shown),
          for (final suggestion in feed.suggestions)
            if (suggestion case DelayedPayoutCandidate(:final transactionId))
              ?_delayed(context, transactionId, transactions, shown, open),
          for (final payment in current.payments)
            ?_offer(context, payment, items, transactions, shown),
          for (final warning in feed.warnings)
            if (warning is SetAsideByRule)
              if (transactions
                      .where((other) => other.id == warning.transactionId)
                      .firstOrNull
                  case final transaction?)
                SetAsideByRuleBlock(
                  key: ValueKey(warning.transactionId),
                  data: data,
                  byRule: warning,
                  origin: byRuleOrigin(
                    context,
                    transaction,
                    accounts,
                    now,
                    timeZone,
                  ),
                  savings: feed.savings,
                  isOffline: offlineSince != null,
                  onOpen: () => open(
                    TransactionScreen(
                      data: data,
                      currency: currency,
                      timeZone: timeZone,
                      id: transaction.id,
                    ),
                  ),
                ),
          ?takenBack,
          // Until the queue is here too, there is nothing to open.
          if (duplicates > 0 && data.isLoaded)
            DuplicatesNote(count: duplicates, onOpen: onReview),
          if (current.reviewCount > duplicates && data.isLoaded)
            _ReviewButton(count: current.reviewCount, onPressed: onReview),
          for (final warning in feed.warnings)
            if (warning case NotOnTrack(:final goalId))
              if (savings[SavingsTarget.goal(goalId)] case final view?)
                WarningBlock(
                  tone: Tone.bad,
                  title: texts.feedNotOnTrack(
                    targetName(texts, items, view.target),
                  ),
                  text: shortfallText(context, view.shortfall, today: today),
                  actions: [
                    TextButton(
                      onPressed: () => open(
                        PotScreen(
                          data: data,
                          currency: currency,
                          timeZone: timeZone,
                          itemId: view.itemId,
                        ),
                      ),
                      child: Text(texts.feedOpenPot),
                    ),
                  ],
                ),
          if (day == PayoutDay.ahead && current.kind == PeriodKind.initial)
            WarningBlock(
              tone: Tone.info,
              icon: Icons.flag_outlined,
              title: texts.feedInitialNote,
              text: texts.feedInitialNoteText,
            ),
        ];
        final forecast = payouts.isEmpty
            ? EmptyState(
                title: texts.feedNoIncome,
                text: texts.feedNoIncomeText,
                action: (
                  label: texts.payoutsSetUp,
                  onPressed: () => open(
                    PayoutSetupScreen(
                      data: data,
                      currency: currency,
                      timeZone: timeZone,
                    ),
                  ),
                ),
              )
            : ForecastChart(
                payouts: payouts,
                today: today,
                isProvisional: provisional,
                onSetLine: feed.warnings.any((warning) => warning is LineNotSet)
                    ? () => openLineForm(
                        context,
                        data: data,
                        currency: currency,
                        items: items,
                        shown: shown,
                      )
                    : null,
              );
        final balancesOf = {
          for (final balance in current.balances) balance.accountId: balance,
        };
        void handleHistory(Account account) => open(
          HistoryScreen(
            data: data,
            currency: currency,
            timeZone: timeZone,
            account: account,
          ),
        );
        void handleBalance(Account account) => open(
          BalanceScreen(
            data: data,
            currency: currency,
            timeZone: timeZone,
            account: account,
          ),
        );
        final second = accounts.where((account) => !account.isPrimary).toList();
        bool isInPeriod(LocalDate day) => switch (current.start) {
          null => true,
          final start => day.compareTo(start) >= 0,
        };
        final planBalances = shown.planAccounts.isEmpty
            ? addFirst
            : _Balances(
                accounts: shown.planAccounts,
                aboveBalance: {
                  for (final warning in feed.warnings)
                    if (warning case SetAsideMoreThanBalance(
                      :final accountId,
                      :final amount,
                    ))
                      accountId: amount,
                },
                others: [
                  for (final warning in feed.warnings)
                    if (warning case Undeposited(:final target, :final amount))
                      if (savings[target] case SavingsView(:final accountId))
                        _Undeposited(
                          name: targetName(texts, items, target),
                          amount: amount,
                          onTap: () => openTransfer(
                            context,
                            data: data,
                            currency: currency,
                            timeZone: timeZone,
                            toId: accountId,
                            target: target,
                            amount: amount,
                          ),
                        ),
                ],
                balances: balancesOf,
                now: now,
                timeZone: timeZone,
                onOpen: handleHistory,
                onEnter: handleBalance,
              );
        // The exchanges of the period stay when their accounts are archived.
        final balances = second.isNotEmpty
            ? planBalances
            : ExchangesDataBuilder(
                data: data,
                timeZone: timeZone,
                builder: (_, exchanges) => _Blocks([
                  planBalances,
                  if (exchanges != null && exchanges.hasAny(isInPeriod))
                    ExchangesCard(exchanges: exchanges, isIn: isInPeriod),
                ]),
              );
        final secondBalances = second.isEmpty
            ? null
            : ExchangesDataBuilder(
                data: data,
                timeZone: timeZone,
                builder: (context, exchanges) => _Balances(
                  title: switch (exchanges?.settings.secondCurrency) {
                    null => texts.secondCurrency,
                    final second => currencyLabel(texts.secondCurrency, second),
                  },
                  accounts: second,
                  aboveBalance: const {},
                  others: [
                    for (final line in [
                      Text(
                        texts.feedSecondNote,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                      if (exchanges != null)
                        ...exchangeLines(context, exchanges, isInPeriod),
                    ])
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppCard.rowPadding,
                        ),
                        child: line,
                      ),
                  ],
                  balances: balancesOf,
                  now: now,
                  timeZone: timeZone,
                  onOpen: handleHistory,
                  onEnter: handleBalance,
                ),
              );
        final road = payouts.isEmpty
            ? null
            : PayoutRoad(
                payouts: payouts,
                plan: items,
                today: today,
                isDelayed: day == PayoutDay.delayed,
                onOpen: (payout) => open(
                  PayoutScreen(
                    data: data,
                    currency: currency,
                    timeZone: timeZone,
                    date: payout.expectedDate,
                  ),
                ),
              );

        final links = PeriodLinks(
          data: data,
          currency: currency,
          timeZone: timeZone,
          today: today,
          allocation: current.allocation,
        );

        return LayoutBuilder(
          builder: (context, constraints) =>
              constraints.maxWidth < _twoColumnsFrom
              ? Section(
                  child: _Blocks([
                    ...top,
                    forecast,
                    balances,
                    ?secondBalances,
                    ?road,
                    links,
                  ]),
                )
              : Section(
                  maxWidth: 3 * Section.width,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: AppSpace.cardPadding,
                    children: [
                      SizedBox(
                        width: Section.width,
                        child: ReadWhole(
                          child: _Blocks([...top, balances, ?secondBalances]),
                        ),
                      ),
                      Expanded(
                        child: ReadWhole(
                          child: _Blocks([forecast, ?road, links]),
                        ),
                      ),
                    ],
                  ),
                ),
        );
      },
    );
  }

  /// The payout that can be confirmed now: from the payday on always, before it
  /// only with a transaction that looks like it.
  Widget? _payout(
    BuildContext context,
    FeedView feed,
    PayoutDay day,
    List<AccountTransaction> transactions,
    FeedData shown,
  ) {
    final expected = feed.canSpend.nextExpectedPayout;
    if (expected == null) return null;

    final inflow = suggestedInflow(feed, expected, transactions);
    if (inflow == null && day == PayoutDay.ahead) return null;

    return PayoutCard(
      data: data,
      currency: currency,
      timeZone: timeZone,
      expected: expected,
      income: feed.payouts.firstOrNull?.income,
      today: dayOf(shown.now),
      inflow: inflow == null ? null : _inflow(inflow, shown),
    );
  }

  /// A late inflow after "there will be no payout". Null while this device does
  /// not have it.
  Widget? _delayed(
    BuildContext context,
    String transactionId,
    List<AccountTransaction> transactions,
    FeedData shown,
    void Function(Widget screen) open,
  ) {
    final texts = AppLocalizations.of(context);
    final inflow = transactions
        .where((transaction) => transaction.id == transactionId)
        .firstOrNull;
    if (inflow == null) return null;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpace.betweenCards,
        children: [
          Semantics(
            header: true,
            child: WholeWords(
              texts.payoutDelayedAsk,
              style: Theme.of(context).textTheme.titleLarge!,
            ),
          ),
          _inflow(inflow, shown),
          MainButton(
            label: texts.payoutDelayedAnswer,
            onPressed: () => open(
              DelayedPayoutScreen(
                data: data,
                currency: currency,
                timeZone: timeZone,
                transactionId: transactionId,
              ),
            ),
          ),
        ],
      ),
    );
  }

  PaymentExpense _inflow(AccountTransaction inflow, FeedData shown) =>
      PaymentExpense(
        transaction: inflow,
        accounts: shown.allAccounts,
        currency: currency,
        now: shown.now,
        timeZone: timeZone,
      );

  /// The transaction that looks like [payment], or in the same place that it was
  /// confirmed just now. Null also when this device does not have the payment or
  /// the transaction.
  Widget? _offer(
    BuildContext context,
    PaymentView payment,
    List<PlanItem> items,
    List<AccountTransaction> transactions,
    FeedData shown,
  ) {
    final PaymentView(:itemId, :occurrence) = payment;
    final plan = paymentOn(items, itemId, occurrence);
    if (plan == null) return null;

    final command = data.confirmedPayment.value;
    final isConfirmed =
        command != null &&
        command.itemId == itemId &&
        command.occurrence == occurrence &&
        command.transactionId == payment.transactionId;
    final match = isConfirmed
        ? PaymentMatch(
            itemId: itemId,
            occurrence: occurrence,
            transactionId: command.transactionId!,
          )
        : shown.feed!.suggestions
              .whereType<PaymentMatch>()
              .where(
                (match) =>
                    match.itemId == itemId && match.occurrence == occurrence,
              )
              .firstOrNull;
    if (match == null) return null;

    final expense = payingOf(
      transactions,
      shown.accounts,
    ).where((transaction) => transaction.id == match.transactionId).firstOrNull;
    if (expense == null && !isConfirmed) return null;

    return SuggestedPayment(
      key: ValueKey(match.transactionId),
      data: data,
      match: match,
      isConfirmed: isConfirmed,
      name: plan.name,
      amount: payment.amount,
      expense: expense == null
          ? null
          : PaymentExpense(
              transaction: expense,
              accounts: shown.accounts,
              currency: currency,
              now: shown.now,
              timeZone: timeZone,
            ),
      today: dayOf(shown.now),
      onOpen: () => Navigator.of(context).push(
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
    );
  }
}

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

class _Loading extends StatelessWidget {
  const _Loading();

  @override
  Widget build(BuildContext context) => SunBlock(
    child: Builder(
      builder: (context) {
        final texts = AppLocalizations.of(context);

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              texts.feedCanSpend,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            Text(texts.devicesLoading),
          ],
        );
      },
    ),
  );
}

class _ReviewButton extends StatelessWidget {
  const _ReviewButton({required this.count, required this.onPressed});

  final int count;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => FilledButton(
    onPressed: onPressed,
    child: Row(
      spacing: AppSpace.betweenCards,
      children: [
        const Icon(Icons.inbox_outlined, size: 24),
        Expanded(child: Text(AppLocalizations.of(context).feedReview(count))),
        const Icon(Icons.chevron_right_rounded, size: 24),
      ],
    ),
  );
}

class _Balances extends StatelessWidget {
  const _Balances({
    required this.accounts,
    required this.balances,
    required this.aboveBalance,
    required this.others,
    required this.now,
    required this.timeZone,
    required this.onOpen,
    required this.onEnter,
    this.title,
  });

  final String? title;
  final List<Account> accounts;
  final Map<String, BalanceView> balances;

  /// What is set aside on an account beyond its balance, by its id.
  final Map<String, Money> aboveBalance;

  /// Under the accounts.
  final List<Widget> others;
  final DateTime now;
  final String timeZone;

  /// Opens the history.
  final ValueChanged<Account> onOpen;

  /// Opens the entry of a balance.
  final ValueChanged<Account> onEnter;

  @override
  Widget build(BuildContext context) => AppCard(
    hasRows: true,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpace.betweenCards,
      children: [
        if (title case final title?)
          Semantics(
            header: true,
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppCard.rowPadding,
              ),
              child: WholeWords(
                title,
                style: Theme.of(context).textTheme.titleMedium!,
              ),
            ),
          ),
        for (final type in AccountType.values)
          for (final account in accounts)
            if (account.type == type)
              _row(context, account, balances[account.id]),
        ...others,
      ],
    ),
  );

  Widget _row(BuildContext context, Account account, BalanceView? balance) {
    final texts = AppLocalizations.of(context);
    final warnings = [
      if (balance != null) ?oldBalanceText(context, balance, now, timeZone),
      if (aboveBalance[account.id] case final amount?)
        texts.feedAboveBalance(moneyText(context, amount)),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AccountLink(
          onTap: () => onOpen(account),
          account: account,
          balance: balance?.available,
          text: balance == null
              ? null
              : balanceText(context, balance, now, timeZone),
          warning: warnings.isEmpty ? null : warnings.join('\n'),
        ),
        if (warnings.isNotEmpty)
          TextButton(
            onPressed: () => onEnter(account),
            child: Text(
              texts.feedEnterBalance,
              semanticsLabel: texts.feedEnterBalanceOf(account.name),
            ),
          ),
      ],
    );
  }
}

/// A contribution of this period that is not set aside yet. Opens the entry of
/// its transfer.
class _Undeposited extends StatelessWidget {
  const _Undeposited({
    required this.name,
    required this.amount,
    required this.onTap,
  });

  final String name;
  final Money amount;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ThemeData(:colorScheme, :textTheme) = Theme.of(context);
    final style = textTheme.bodyMedium!;

    return Control(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(
        horizontal: AppCard.rowPadding,
        vertical: AppSpace.betweenCards,
      ),
      style: controlStyle(
        colorScheme,
        content: colorScheme.onSurface,
        fill: Tone.warn.colors(context).background,
      ),
      child: Row(
        spacing: AppSpace.inline,
        children: [
          Expanded(
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              spacing: AppSpace.inline,
              children: [
                WholeWords(
                  AppLocalizations.of(context).feedNotYet(name),
                  style: style,
                ),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    moneyText(context, amount),
                    style: style.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right_rounded, size: 24),
        ],
      ),
    );
  }
}
