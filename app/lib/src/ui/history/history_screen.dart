import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/account.dart';
import '../../local/account_transaction.dart';
import '../../local/duplicate.dart';
import '../../local/time_zone.dart';
import '../../local/transfer.dart';
import '../../local/settings.dart';
import '../../local/user_data.dart';
import '../accounts/archive_text.dart';
import '../accounts/restore_button.dart';
import '../app_card.dart';
import '../day_text.dart';
import '../debts/debt_text.dart';
import '../debts/debts_builder.dart';
import '../empty_state.dart';
import '../entry/balance_screen.dart';
import '../entry/entry_builder.dart';
import '../entry/entry_screen.dart';
import '../exchange/exchange_builder.dart';
import '../feed/balance_text.dart';
import '../feed/can_spend.dart';
import '../feed/feed_builder.dart';
import '../feed/feed_notes.dart';
import '../ledger/ledger_builder.dart';
import '../ledger/ledger_text.dart';
import '../money_text.dart';
import '../read_whole.dart';
import '../review/review_section.dart';
import '../savings/savings_text.dart';
import '../screen_layout.dart';
import '../section.dart';
import '../sun_block.dart';
import '../theme.dart';
import '../tone.dart';
import '../warning_block.dart';
import 'history_builder.dart';
import 'joined_notes.dart';
import 'stale_hold_card.dart';
import 'transaction_line.dart';
import 'transaction_screen.dart';
import 'transaction_text.dart';

/// Two columns: the second one is at least as wide as a phone.
const _twoColumnsFrom =
    2 * Section.width + AppSpace.cardPadding + 2 * AppSpace.screenEdge;

/// One account: what is on it and its transactions, the last one first (UC-14).
class HistoryScreen extends StatelessWidget {
  const HistoryScreen({
    required this.data,
    required this.currency,
    required this.timeZone,
    required this.account,
    super.key,
  });

  final UserData data;

  /// The primary one.
  final Currency currency;

  /// Of the user.
  final String timeZone;

  /// As it was when the screen was opened.
  final Account account;

  @override
  Widget build(BuildContext context) => StreamBuilder(
    stream: data.settings,
    builder: (_, settings) => _buildHistory(settings.data),
  );

  Widget _buildHistory(Settings? settings) => HistoryBuilder(
    data: data,
    timeZone: timeZone,
    title: account.name,
    builder: (_, shown, all) => ValueListenableBuilder(
      valueListenable: data.joined,
      builder: (_, _, _) => StreamBuilder(
        stream: data.transfers,
        builder: (_, transfers) => StreamBuilder(
          stream: data.records,
          builder: (_, records) => StreamBuilder(
            stream: data.duplicates,
            builder: (_, duplicates) => StreamBuilder(
              stream: data.allAccounts,
              builder: (_, accounts) => DebtsDataBuilder(
                data: data,
                timeZone: timeZone,
                builder: (_, debts) => LedgerDataBuilder(
                  data: data,
                  timeZone: timeZone,
                  builder: (context, ledger) => _build(
                    context,
                    shown,
                    all,
                    transfers.data ?? const [],
                    records.data ?? const [],
                    duplicates.data,
                    accounts.data ?? shown.accounts,
                    debts,
                    ledger,
                    settings,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );

  Widget _build(
    BuildContext context,
    FeedData shown,
    List<AccountTransaction> all,
    List<Transfer> transfers,
    List<TransactionRecord> records,
    List<DuplicateItem>? duplicates,
    // Also those of the archive.
    List<Account> accounts,
    DebtsData? debts,
    LedgerData? ledger,
    Settings? settings,
  ) {
    final texts = AppLocalizations.of(context);
    final own = account.isPrimary ? currency : settings?.currencyOf(account);
    if (own == null) {
      return ScreenLayout(
        header: BackHeader(title: account.name),
        children: [AppCard(child: Text(texts.devicesLoading))],
      );
    }

    if (settings?.hides(own) ?? false) {
      return ScreenLayout(
        header: BackHeader(title: texts.secondCurrency),
        children: [SecondCurrencyOff(data: data)],
      );
    }

    void open(Widget screen) =>
        Navigator.of(context)
            .push(MaterialPageRoute<void>(builder: (_) => screen));
    void handleAdd() => open(
      EntryScreen(
        data: data,
        currency: currency,
        timeZone: timeZone,
        account: account,
      ),
    );

    final isActive = shown.accounts.any((other) => other.id == account.id);

    if (!isActive && accounts.every((other) => other.id != account.id)) {
      return ScreenLayout(
        header: BackHeader(title: account.name),
        children: [
          WarningBlock(
            tone: Tone.info,
            title: texts.historyAccountGone,
            text: texts.historyAccountGoneText,
          ),
        ],
      );
    }

    final balance = shown.feed?.current.balances
        .where((balance) => balance.accountId == account.id)
        .firstOrNull;
    final days = <LocalDate, List<AccountTransaction>>{};
    for (final transaction in all) {
      if (transaction.accountId != account.id) continue;

      (days[transaction.occurredOn] ??= []).add(transaction);
    }

    final undecided = pairsOf(duplicates ?? const [], records)
        .where(
          (pair) =>
              pair.item.isWaiting &&
              pair.later.transaction.accountId == account.id,
        )
        .length;

    // Until they are read, a hold can be one of them.
    final staleHolds = duplicates == null
        ? const <AccountTransaction>[]
        : staleHoldsOf(
            records,
            all,
            duplicates,
            accountId: account.id,
            today: dayOf(shown.now),
          );
    void handleOpen(AccountTransaction transaction) => open(
      TransactionScreen(
        data: data,
        currency: currency,
        timeZone: timeZone,
        id: transaction.id,
      ),
    );

    final archived = isActive
        ? null
        : accounts.firstWhere((other) => other.id == account.id);
    final lastBalance = archived == null
        ? null
        : lastBalanceOf(archived, shown.feed);
    final note = archived != null
        ? archivedOn(context, archived.archivedAt, shown.now, timeZone)
        : accountNote(texts, account);
    final top = [
      BackHeader(
        title: account.name,
        subtitle: account.isPrimary ? note : currencyLabel(note, own),
      ),
      if (shown.offlineSince != null) OfflineMark(shown: shown),
      ?joinedNotes(
        data: data,
        currency: currency,
        timeZone: timeZone,
        accounts: accounts,
        all: all,
      ),
      if (archived != null) ...[
        WarningBlock(
          tone: Tone.info,
          title: texts.historyArchived,
          text: lastBalance == null
              ? texts.historyArchivedText
              : texts.historyArchivedBalance(
                  moneyText(context, lastBalance.available),
                ),
        ),
        for (final line in restoreEffect(context, archived, lastBalance))
          Text(line),
        RestoreButton(
          data: data,
          kind: ArchivedKind.account,
          id: archived.id,
          name: archived.name,
          label: texts.accountRestore,
          done: texts.accountRestored,
          isOffline: shown.offlineSince != null,
        ),
        if (shown.offlineSince != null) ButtonNote(texts.connectionNeeded),
      ],
      if (shown.feed == null)
        NoFeedBlock(
          isUnreadable: shown.isUnreadable,
          data: data,
          currency: currency,
          timeZone: timeZone,
        ),
      if (balance != null && isActive)
        _Balance(
          balance: balance,
          isProvisional: shown.hasUnsent,
          now: shown.now,
          timeZone: timeZone,
        ),
      for (final warning in shown.feed?.warnings ?? const <Warning>[])
        if (warning is SetAsideMoreThanBalance &&
            warning.accountId == account.id &&
            balance != null)
          _Tied(
            data: data,
            account: account,
            feed: shown.feed!,
            above: warning.amount,
            tied: balance.available + warning.amount,
          ),
      if (isActive)
        Wrap(
          spacing: AppSpace.inline,
          runSpacing: AppSpace.inline,
          children: [
            SecondaryButton(
              label: texts.balanceTitle,
              onPressed: () => open(
                BalanceScreen(
                  data: data,
                  currency: currency,
                  timeZone: timeZone,
                  account: account,
                ),
              ),
            ),
            if (days.isNotEmpty)
              SecondaryButton(label: texts.historyAdd, onPressed: handleAdd),
          ],
        ),
      // With a connection they are sent in a moment.
      if (shown.hasUnsent && shown.offlineSince != null)
        WarningBlock(
          tone: Tone.info,
          title: texts.historyUnsent,
          text: texts.historyUnsentText,
        ),
      if (undecided > 0)
        DuplicatesNote(
          count: undecided,
          onOpen: () => open(
            ReviewSection(
              data: data,
              currency: currency,
              timeZone: timeZone,
              isScreen: true,
            ),
          ),
        ),
      for (final hold in staleHolds)
        StaleHoldCard(
          key: ValueKey(hold.id),
          data: data,
          hold: hold,
          isOfTransfer: hold.isTransfer && hold.otherSideIn(all) != null,
          debt: debts?.linkedTo(hold.id),
          ledger: ledger,
          hasSecond: settings?.hasSecondCurrency ?? true,
          currency: own,
          today: dayOf(shown.now),
          isOffline: shown.offlineSince != null,
          onOpen: () => handleOpen(hold),
        ),
      if (days.isEmpty && !data.isLoaded)
        WarningBlock(
          tone: Tone.info,
          title: texts.historyNotLoaded,
          text: texts.historyNotLoadedText,
        )
      else if (days.isEmpty && isActive)
        EmptyState(
          title: texts.historyEmpty,
          text: texts.historyEmptyText,
          action: (label: texts.historyAdd, onPressed: handleAdd),
        ),
    ];
    final list = [
      for (final MapEntry(key: day, value: transactions) in days.entries)
        // Those with a card are not here as well.
        if (transactions.where((one) => !staleHolds.contains(one)).toList()
            case final transactions when transactions.isNotEmpty)
          _Day(
            title: day == dayOf(shown.now)
                ? texts.today
                : dayText(context, day, today: dayOf(shown.now)),
            transactions: transactions,
            otherAccountOf: (transaction) =>
                otherAccountName(transaction, all, accounts),
            purposeOf: (transaction) =>
                transferOf(transfers, transaction)?.assignment,
            debtOf: (transaction) => switch ((
              debts?.linkedTo(transaction.id),
              ledger?.linkedTo(transaction.assignment),
            )) {
              (final debt?, _) => linkedDebtText(texts, debt),
              (_, final linked?) => linkedRecordText(texts, linked),
              _ => null,
            },
            currency: own,
            timeZone: timeZone,
            onOpen: handleOpen,
          ),
    ];

    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) =>
              constraints.maxWidth < _twoColumnsFrom || days.isEmpty
              ? Center(
                  child: SizedBox(
                    width: Section.width,
                    child: _Blocks([...top, ...list]),
                  ),
                )
              : Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth: 3 * Section.width,
                    ),
                    child: Row(
                      children: [
                        SizedBox(
                          width: Section.width,
                          child: ReadWhole(
                            child: _Blocks(top, isPrimary: false),
                          ),
                        ),
                        Expanded(child: ReadWhole(child: _Blocks(list))),
                      ],
                    ),
                  ),
                ),
        ),
      ),
    );
  }
}

/// Only what is near the window is built: a history can be of many years.
class _Blocks extends StatelessWidget {
  const _Blocks(this.children, {this.isPrimary = true});

  final List<Widget> children;

  /// The keys of the keyboard scroll this one.
  final bool isPrimary;

  @override
  Widget build(BuildContext context) => ListView.separated(
    primary: isPrimary,
    padding: const EdgeInsets.symmetric(
      horizontal: AppSpace.screenEdge,
      vertical: AppSpace.cardPadding,
    ),
    itemCount: children.length,
    separatorBuilder: (_, _) => const SizedBox(height: AppSpace.betweenCards),
    itemBuilder: (_, index) => children[index],
  );
}

/// More is set aside than there is on the [account], and for what (UC-6.3). How
/// to enter its balance is under it.
class _Tied extends StatelessWidget {
  const _Tied({
    required this.data,
    required this.account,
    required this.feed,
    required this.above,
    required this.tied,
  });

  final UserData data;
  final Account account;
  final FeedView feed;
  final Money above;

  /// All that is set aside.
  final Money tied;

  @override
  Widget build(BuildContext context) => StreamBuilder(
    stream: data.planItems,
    builder: (context, items) {
      final texts = AppLocalizations.of(context);
      final textTheme = Theme.of(context).textTheme;
      final reserve = feed.current.reserve;

      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpace.betweenCards,
        children: [
          WarningBlock(
            tone: Tone.warn,
            title: texts.feedAboveBalance(moneyText(context, above)),
            text:
                '${texts.historyTied(moneyText(context, tied))}\n'
                '${texts.feedAboveBalanceText(account.name)}',
          ),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSpace.betweenCards,
              children: [
                for (final (name, amount) in [
                  for (final view in feed.savings)
                    if (view.accountId == account.id &&
                        view.accumulated.minor > 0)
                      (
                        targetName(texts, items.data ?? const [], view.target),
                        view.accumulated,
                      ),
                  if (reserve?.accountId == account.id &&
                      reserve!.amount.minor > 0)
                    (texts.breakdownReserve, reserve.amount),
                ])
                  AmountLine(
                    label: name,
                    amount: amount,
                    style: textTheme.bodyLarge!,
                    amountStyle: textTheme.bodyLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
              ],
            ),
          ),
        ],
      );
    },
  );
}

class _Balance extends StatelessWidget {
  const _Balance({
    required this.balance,
    required this.isProvisional,
    required this.now,
    required this.timeZone,
  });

  final BalanceView balance;
  final bool isProvisional;

  /// On the clocks of [timeZone].
  final DateTime now;
  final String timeZone;

  @override
  Widget build(BuildContext context) => SunBlock(
    isNegative: balance.available.isNegative,
    child: Builder(
      builder: (context) {
        final textTheme = Theme.of(context).textTheme;

        return MergeSemantics(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                AppLocalizations.of(context).balanceNow,
                style: textTheme.bodyLarge,
              ),
              MainNumber(
                amount: balance.available,
                style: textTheme.displayMedium,
              ),
              Text(
                balanceText(context, balance, now, timeZone),
                style: textTheme.bodyMedium,
              ),
              if (isProvisional) const ProvisionalMark(),
            ],
          ),
        );
      },
    ),
  );
}

class _Day extends StatelessWidget {
  const _Day({
    required this.title,
    required this.transactions,
    required this.otherAccountOf,
    required this.purposeOf,
    required this.debtOf,
    required this.currency,
    required this.timeZone,
    required this.onOpen,
  });

  final String title;
  final List<AccountTransaction> transactions;
  final String? Function(AccountTransaction transaction) otherAccountOf;
  final Assignment? Function(AccountTransaction transaction) purposeOf;
  final String? Function(AccountTransaction transaction) debtOf;
  final Currency currency;
  final String timeZone;
  final ValueChanged<AccountTransaction> onOpen;

  @override
  Widget build(BuildContext context) {
    final ThemeData(:colorScheme, :textTheme) = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpace.inline,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 10),
          child: Semantics(
            header: true,
            child: Text(
              title,
              style: textTheme.bodyMedium?.copyWith(
                color: colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
        AppCard(
          hasRows: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpace.inline,
            children: [
              for (final transaction in transactions)
                TransactionLine(
                  transaction: transaction,
                  otherAccount: otherAccountOf(transaction),
                  purpose: purposeOf(transaction),
                  debt: debtOf(transaction),
                  currency: currency,
                  timeZone: timeZone,
                  onTap: () => onOpen(transaction),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
