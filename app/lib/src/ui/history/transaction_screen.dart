import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/account.dart';
import '../../local/account_transaction.dart';
import '../../local/debt.dart';
import '../../local/exchange.dart';
import '../../local/time_zone.dart';
import '../../local/transfer.dart';
import '../../local/user_data.dart';
import '../accounts/restore_first.dart';
import '../app_card.dart';
import '../assign/assign_screen.dart';
import '../assign/assign_subject.dart';
import '../accounts/restore_button.dart';
import '../assign/taken_card.dart';
import '../card_columns.dart';
import '../day_text.dart';
import '../debts/counterparty_screen.dart';
import '../debts/debt_text.dart';
import '../debts/debts_builder.dart';
import '../done_message.dart';
import '../entry.dart';
import '../entry/moment_field.dart';
import '../exchange/exchange_builder.dart';
import '../exchange/exchange_form_screen.dart';
import '../exchange/exchange_text.dart';
import '../feed/can_spend.dart';
import '../feed/feed_notes.dart';
import '../ledger/ledger_builder.dart';
import '../ledger/ledger_text.dart';
import '../ledger/record_screen.dart';
import '../module_off_block.dart';
import '../money_text.dart';
import '../pairs/pair_text.dart';
import '../payout/replace_transaction_screen.dart';
import '../savings/by_rule.dart';
import '../savings/open_split.dart';
import '../savings/savings_text.dart';
import '../screen_layout.dart';
import '../theme.dart';
import '../tone.dart';
import '../warning_block.dart';
import '../whole_words.dart';
import '../review/decided_card.dart';
import 'back_to_review.dart';
import 'delete_transaction_screen.dart';
import 'edit_transaction_screen.dart';
import 'history_builder.dart';
import 'history_road.dart';
import 'joined_records.dart';
import 'transaction_gone.dart';
import 'transaction_summary.dart';
import 'transaction_text.dart';
import 'transfer_route.dart';

/// One transaction, and what was corrected in it (UC-25).
class TransactionScreen extends StatelessWidget {
  const TransactionScreen({
    required this.data,
    required this.currency,
    required this.timeZone,
    required this.id,
    this.isOverSplit = false,
    super.key,
  });

  final UserData data;

  /// The primary one.
  final Currency currency;

  /// Of the user.
  final String timeZone;
  final String id;

  /// It was opened from `SplitScreen`, which asks where the money is from: here
  /// the answer is only shown.
  final bool isOverSplit;

  void _handleEdit(
    BuildContext context,
    AccountTransaction transaction,
    AccountTransaction? otherSide,
    Currency currency,
  ) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => switch (transaction.assignment) {
        // Both amounts are needed (UC-21).
        Exchange(:final exchangeId) => ExchangeFormScreen(
          data: data,
          timeZone: timeZone,
          exchangeId: exchangeId,
        ),
        _ => EditTransactionScreen(
          data: data,
          currency: currency,
          timeZone: timeZone,
          transaction: transaction,
          otherSide: otherSide,
        ),
      },
    ),
  );

  Future<void> _handleDelete(
    BuildContext context,
    AccountTransaction transaction,
    AccountTransaction? otherSide,
    Currency currency,
  ) async {
    final texts = AppLocalizations.of(context);
    final isDeleted = await Navigator.of(context).push(
      MaterialPageRoute<bool>(
        builder: (_) => DeleteTransactionScreen(
          data: data,
          currency: currency,
          timeZone: timeZone,
          transaction: transaction,
          otherSide: otherSide,
        ),
      ),
    );

    // There is nothing to show here any more.
    if (isDeleted == true && context.mounted) {
      closeWith(context, texts.transactionDeleted);
    }
  }

  void _handleReplace(BuildContext context) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => ReplaceTransactionScreen(
        data: data,
        currency: currency,
        timeZone: timeZone,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) =>
      ExchangesDataBuilder(data: data, timeZone: timeZone, builder: _build);

  Widget _build(BuildContext context, ExchangesData? exchanges) {
    final texts = AppLocalizations.of(context);

    return StreamBuilder(
      stream: data.reviewItems,
      builder: (_, items) => HistoryBuilder(
        data: data,
        timeZone: timeZone,
        title: texts.entryTransaction,
        builder: (_, shown, all) => DebtsDataBuilder(
          data: data,
          timeZone: timeZone,
          builder: (_, debts) => LedgerDataBuilder(
            data: data,
            timeZone: timeZone,
            builder: (_, ledger) => StreamBuilder(
              stream: data.transfers,
              builder: (_, transfers) => StreamBuilder(
                stream: data.allAccounts,
                builder: (_, allAccounts) => StreamBuilder(
                  stream: data.periods,
                  builder: (context, periods) {
                    final scheme = Theme.of(context).colorScheme;
                    final transaction = all
                        .where((transaction) => transaction.id == id)
                        .firstOrNull;

                    if (transaction == null) {
                      return StreamBuilder(
                        stream: data.hiddenTransactions,
                        builder: (_, hidden) =>
                            hidden.data?.contains(id) ?? true
                            ? ScreenLayout(
                                header: BackHeader(
                                  title: texts.entryTransaction,
                                ),
                                children: [
                                  if (hidden.hasData)
                                    SecondCurrencyOff(data: data)
                                  else
                                    AppCard(child: Text(texts.devicesLoading)),
                                ],
                              )
                            : TransactionGone(title: texts.entryTransaction),
                      );
                    }

                    if (exchanges == null ||
                        transaction.assignment is Debt && debts == null ||
                        transaction.assignment?.sharedRecordId != null &&
                            ledger == null) {
                      return ScreenLayout(
                        header: BackHeader(title: texts.entryTransaction),
                        children: [AppCard(child: Text(texts.devicesLoading))],
                      );
                    }

                    final currency = exchanges.settings.currencyOf(
                      exchanges.account(transaction.accountId),
                    )!;
                    final debt = debts?.linkedTo(id);
                    final linked = ledger?.linkedTo(transaction.assignment);

                    final otherSide = transaction.otherSideIn(all);
                    // Also those of the archive: a transaction keeps its account.
                    final accounts = allAccounts.data ?? shown.accounts;
                    final transfer = transferOf(
                      transfers.data ?? const [],
                      transaction,
                    );
                    final purpose = transfer?.assignment;
                    final otherAccount = otherAccountName(
                      transaction,
                      all,
                      accounts,
                    );
                    final debit = transaction.minor < 0
                        ? transaction
                        : otherSide;
                    // The item of a transfer can be that of its other side.
                    final reviewItems = (items.data ?? const []).where(
                      (item) =>
                          item.transactionId == id ||
                          otherSide != null &&
                              item.transactionId == otherSide.id,
                    );
                    final wasInReview = reviewItems.isNotEmpty;
                    final waitingItem = reviewItems
                        .where((item) => item.isWaiting)
                        .firstOrNull;

                    final isClosed = isOfClosedGoal(
                      purpose ?? debit?.assignment,
                      shown.feed,
                    );
                    final correctable = transaction.correctable(
                      otherSide,
                      purpose,
                    );
                    final canBeDeleted = transaction.canBeDeleted(purpose);
                    // Null: it is no payout, or its period is not known.
                    final payoutPeriod = switch (transaction.assignment) {
                      Payout(:final payoutId) =>
                        periods.data
                            ?.where((period) => period.payoutId == payoutId)
                            .firstOrNull,
                      _ => null,
                    };
                    final isPayout = transaction.assignment is Payout;
                    final payer = archivedPayer(
                      transaction,
                      shown.feed,
                      accounts,
                    );
                    final isDebt = transaction.assignment is Debt;
                    final isDebtOff = isDebt && !debts!.isOn;
                    // It would count at once, and the account does not.
                    final isDebtInArchive =
                        isDebt &&
                        shown.accounts.every(
                          (account) => account.id != transaction.accountId,
                        );
                    final archivedPerson =
                        isDebt && debt != null && debt.person.isArchived
                        ? debt.person
                        : null;
                    final exchange = switch (transaction.assignment) {
                      Exchange(:final exchangeId) => exchanges.record(
                        exchangeId,
                      ),
                      _ => null,
                    };
                    final isExchange = transaction.assignment is Exchange;
                    // Nothing is changed before both sides are there.
                    final isSideHidden = isExchange && otherSide == null;
                    final isExchangeInArchive =
                        isExchange &&
                        [transaction, ?otherSide].any(
                          (side) => shown.accounts.every(
                            (account) => account.id != side.accountId,
                          ),
                        );
                    final isSharedOff =
                        transaction.assignment?.sharedRecordId != null &&
                        !ledger!.isOn;
                    final brokenWith =
                        linked == null ||
                            linked.pair.status == PairStatus.active
                        ? null
                        : linked.pair;
                    final undone = ledger == null
                        ? null
                        : undoneText(texts, ledger, transaction);
                    final isOff = isDebtOff || isSideHidden || isSharedOff;
                    final sidesAreHeld =
                        transaction.isHold || (otherSide?.isHold ?? false);
                    final isOpenPayout =
                        payoutPeriod != null && payoutPeriod.end == null;
                    final lock = isClosed
                        ? (texts.spentClosed, texts.spentClosedText)
                        : isPayout
                        ? isOpenPayout
                              ? (
                                  texts.payoutLockedTitle,
                                  texts.payoutLockedText,
                                )
                              : (
                                  texts.transactionLocked,
                                  payoutPeriod == null
                                      ? texts.transactionLockedPayout
                                      : texts.transactionLockedPayoutClosed,
                                )
                        : correctable != Correctable.nothing
                        ? null
                        : (
                            texts.transferLocked,
                            transaction.isHold && otherSide == null
                                ? texts.correctLockedHold
                                : sidesAreHeld
                                ? texts.correctLockedHoldSide
                                : texts.correctLockedUnknown,
                          );

                    return ScreenLayout(
                      header: BackHeader(title: texts.entryTransaction),
                      actions: [
                        if (correctable != Correctable.nothing &&
                            !isClosed &&
                            !isSideHidden &&
                            (!isPayout || isOpenPayout))
                          MainButton(
                            label: isPayout
                                ? texts.payoutCorrect
                                : texts.transactionEdit,
                            onPressed: () => _handleEdit(
                              context,
                              transaction,
                              otherSide,
                              currency,
                            ),
                          ),
                        if (isOpenPayout)
                          SecondaryButton(
                            label: texts.payoutReplace,
                            onPressed: () => _handleReplace(context),
                          ),
                        if (canBeDeleted && !isClosed && !isSideHidden)
                          TextButton(
                            onPressed: () => _handleDelete(
                              context,
                              transaction,
                              otherSide,
                              currency,
                            ),
                            style: controlStyle(scheme, content: scheme.error),
                            child: Text(texts.deleteAction),
                          ),
                      ],
                      children: [
                        if (shown.offlineSince != null)
                          OfflineMark(shown: shown),
                        TransactionSummary(
                          transaction: transaction,
                          accountName: _nameOf(
                            texts,
                            accounts,
                            transaction.accountId,
                          ),
                          otherAccount: otherAccount,
                          purpose: purpose,
                          currency: currency,
                          showsCode: exchanges.settings.showsCode(
                            currency,
                            purpose ?? transaction.assignment,
                          ),
                          now: shown.now,
                          timeZone: timeZone,
                        ),
                        if (debt != null)
                          AppCard(
                            hasRows: true,
                            child: Entry(
                              title: linkedDebtText(texts, debt),
                              text: switch (debt.balance) {
                                null => null,
                                Money(minor: 0) => texts.debtSettled,
                                final balance => debtNamedText(
                                  context,
                                  debt.person.name,
                                  balance,
                                ),
                              },
                              onTap: () => Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => CounterpartyScreen(
                                    data: data,
                                    currency: currency,
                                    timeZone: timeZone,
                                    id: debt.person.id,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        if (linked != null)
                          AppCard(
                            hasRows: true,
                            child: Entry(
                              title: linkedRecordText(texts, linked),
                              text: switch (linked.balance) {
                                null => null,
                                final balance => ledgerBalanceText(
                                  context,
                                  partnerText(texts, linked.pair),
                                  balance,
                                  showsCode: ledger!.showsCode(
                                    balance.currency,
                                  ),
                                ),
                              },
                              onTap: () => Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => RecordScreen(
                                    data: data,
                                    currency: this.currency,
                                    timeZone: timeZone,
                                    id: linked.record.id,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        if (undone != null)
                          WarningBlock(tone: Tone.info, title: undone),
                        _Facts(
                          data: data,
                          transaction: transaction,
                          purpose: purpose,
                          otherSide: otherSide,
                          covered: shown.feed?.current.reserve?.expenses
                              .where((expense) => expense.transactionId == id)
                              .firstOrNull,
                          accounts: accounts,
                          now: shown.now,
                        ),
                        if (exchange != null && !isSideHidden)
                          _ExchangeCard(amounts: exchanges.amountsOf(exchange)),
                        if (isDebtOff)
                          ModuleOffBlock(
                            data: data,
                            title: texts.debtModuleOff,
                          ),
                        if (isSharedOff)
                          ModuleOffBlock(
                            data: data,
                            title: texts.ledgerModuleOff,
                          ),
                        if (brokenWith != null)
                          WarningBlock(
                            tone: Tone.info,
                            title: brokenPurposeText(texts, brokenWith),
                            text: texts.pairBrokenText,
                          ),
                        if (isSideHidden) ExchangeSideHidden(data: data),
                        JoinedRecords(
                          key: const ValueKey('joined'),
                          data: data,
                          transaction: transaction,
                          accounts: accounts,
                          currency: currency,
                          now: shown.now,
                          timeZone: timeZone,
                          isOffline: shown.offlineSince != null,
                          isWaiting: (id) => (items.data ?? const []).any(
                            (item) =>
                                item.isWaiting && item.transactionId == id,
                          ),
                          onOpen: (id) => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => TransactionScreen(
                                data: data,
                                currency: currency,
                                timeZone: timeZone,
                                id: id,
                              ),
                            ),
                          ),
                        ),
                        if (transfer != null &&
                            purpose is ToSavings &&
                            isAlone(transfer))
                          _Origin(
                            origin: originOf(transfer),
                            canChange: !isClosed && !isOverSplit,
                            onChange:
                                shown.offlineSince != null || shown.feed == null
                                ? null
                                : () => openSplit(
                                    context,
                                    data: data,
                                    timeZone: timeZone,
                                    shown: shown,
                                    transfer: transfer,
                                    assignment: purpose,
                                    side: transaction,
                                    fromId: transfer.otherAccountId,
                                    toId: transaction.accountId,
                                  ),
                          ),
                        if (debit != null && !isOff)
                          TakenCard(
                            data: data,
                            currency: currency,
                            timeZone: timeZone,
                            debit: debit,
                            name: transactionName(
                              texts,
                              transaction,
                              otherAccount: otherAccount,
                              purpose: purpose,
                            ),
                            shown: shown,
                            all: all,
                          ),
                        if (!isOff)
                          _ByRule(
                            data: data,
                            transaction: transaction,
                            currency: currency,
                            origin: byRuleOrigin(
                              context,
                              transaction,
                              shown.accounts,
                              shown.now,
                              timeZone,
                            ),
                            savings: shown.feed?.savings,
                            isOffline: shown.offlineSince != null,
                          ),
                        if (payer != null)
                          RestoreFirst(
                            data: data,
                            account: payer,
                            isOffline: shown.offlineSince != null,
                          ),
                        if (transfers.hasData &&
                            !isClosed &&
                            payer == null &&
                            !isOff)
                          _ChangePurpose(
                            data: data,
                            subject:
                                (
                                  items, {
                                  required hasDebts,
                                  required hasSecond,
                                }) => AssignSubject(
                                  data: data,
                                  currency: currency,
                                  timeZone: timeZone,
                                  transaction: transaction,
                                  transfer: transfer,
                                  all: all,
                                  items: items,
                                  shown: shown,
                                  hasDebts: hasDebts,
                                  hasSecond: hasSecond,
                                  debt: debt,
                                  ledger: ledger,
                                  itemId: waitingItem?.id,
                                ),
                            isOffline: shown.offlineSince != null,
                          ),
                        if (transfers.hasData && !isOff)
                          BackToReview(
                            key: const ValueKey('review'),
                            data: data,
                            transaction: transaction,
                            transfer: transfer,
                            currency: currency,
                            timeZone: timeZone,
                            savings: shown.feed?.savings,
                            wasInReview: wasInReview,
                            isWaiting:
                                wasInReview && transaction.isWaiting ||
                                transaction.isTransfer && waitingItem != null,
                            canUndo:
                                !isClosed &&
                                payer == null &&
                                !isDebtInArchive &&
                                !isExchangeInArchive &&
                                archivedPerson == null &&
                                brokenWith == null &&
                                canUndoReview(transaction, transfer) &&
                                (wasInReview ||
                                    canCancel(
                                      purpose ?? transaction.assignment,
                                      isWhole: otherSide != null,
                                    )),
                            isOffline: shown.offlineSince != null,
                          ),
                        // It would not help before the module is on.
                        if (isDebtInArchive && !isDebtOff)
                          WarningBlock(
                            tone: Tone.info,
                            title: texts.debtInArchive,
                          ),
                        if (isExchangeInArchive && !isSideHidden)
                          WarningBlock(
                            tone: Tone.info,
                            title: texts.exchangeInArchive,
                          ),
                        if (archivedPerson case Counterparty(
                          :final id,
                          :final name,
                        ))
                          CardGroup(
                            children: [
                              WarningBlock(
                                tone: Tone.info,
                                title: texts.debtPersonInArchive(name),
                              ),
                              RestoreButton(
                                data: data,
                                kind: ArchivedKind.counterparty,
                                id: id,
                                name: name,
                                label: texts.archiveRestore,
                                done: texts.personRestored,
                                isOffline: shown.offlineSince != null,
                              ),
                              if (shown.offlineSince != null)
                                ButtonNote(texts.connectionNeeded),
                            ],
                          ),
                        if (lock case (final title, final text)
                            when !isSideHidden)
                          WarningBlock(
                            tone: Tone.info,
                            title: title,
                            text: text,
                          ),
                        StreamBuilder(
                          stream: data.transactionChanges,
                          builder: (_, changes) => _History(
                            transaction: transaction,
                            changes: changesOf(changes.data ?? const [], id),
                            rates: isSideHidden
                                ? const []
                                : exchange?.changes ?? const [],
                            accounts: accounts,
                            now: shown.now,
                            timeZone: timeZone,
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Says what the transaction was, or something else than before.
class _ChangePurpose extends StatelessWidget {
  const _ChangePurpose({
    required this.data,
    required this.subject,
    required this.isOffline,
  });

  final UserData data;

  /// With the items of the plan.
  final AssignSubject Function(
    List<PlanItem> items, {
    required bool hasDebts,
    required bool hasSecond,
  })
  subject;
  final bool isOffline;

  @override
  Widget build(BuildContext context) => StreamBuilder(
    stream: data.settings,
    builder: (_, settings) => StreamBuilder(
      stream: data.planItems,
      builder: (context, items) {
        final texts = AppLocalizations.of(context);
        final subject = this.subject(
          items.data ?? const [],
          hasDebts: settings.data?.hasDebts ?? false,
          hasSecond: settings.data?.hasSecondCurrency ?? false,
        );

        return !subject.canChange
            ? const SizedBox.shrink()
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: AppSpace.inline,
                children: [
                  SecondaryButton(
                    label: subject.itemId == null
                        ? texts.assignChange
                        : texts.assignSay,
                    // Else the buttons under it would move.
                    onPressed: isOffline || !items.hasData || !settings.hasData
                        ? null
                        : () => openAssign(context, subject),
                  ),
                  if (isOffline) ButtonNote(texts.connectionNeeded),
                ],
              );
      },
    ),
  );
}

/// What a rule has set aside of the [transaction], also when its period is
/// closed. Nothing for any other.
class _ByRule extends StatelessWidget {
  const _ByRule({
    required this.data,
    required this.transaction,
    required this.currency,
    required this.origin,
    required this.savings,
    required this.isOffline,
  });

  final UserData data;
  final AccountTransaction transaction;
  final Currency currency;
  final String origin;
  final List<SavingsView>? savings;
  final bool isOffline;

  @override
  Widget build(BuildContext context) => StreamBuilder(
    stream: data.transfers,
    builder: (_, transfers) => ValueListenableBuilder(
      valueListenable: data.takenBack,
      builder: (_, takenBack, _) {
        final transfer = transferOf(transfers.data ?? const [], transaction);

        if (transfer case (
          isByRule: true,
          assignment: ToSavings(splits: [final part]),
          debitId: _,
          creditId: _,
          otherAccountId: _,
        )) {
          return SetAsideByRuleBlock(
            data: data,
            byRule: SetAsideByRule(
              transactionId: transaction.id,
              target: part.target,
              amount: part.amount,
            ),
            origin: origin,
            savings: savings,
            isOffline: isOffline,
          );
        }

        return takenBack == null || takenBack.transactionId != transaction.id
            ? const SizedBox.shrink()
            : TakenBackBlock(
                data: data,
                byRule: takenBack,
                transaction: transaction,
              );
      },
    ),
  );
}

String _nameOf(AppLocalizations texts, List<Account> accounts, String id) =>
    accounts.where((account) => account.id == id).firstOrNull?.name ??
    texts.transactionNoAccount;

class _Facts extends StatelessWidget {
  const _Facts({
    required this.data,
    required this.transaction,
    required this.purpose,
    required this.otherSide,
    required this.covered,
    required this.accounts,
    required this.now,
  });

  final UserData data;
  final AccountTransaction transaction;

  /// Of its transfer.
  final Assignment? purpose;

  /// Of a transfer. Null when it is not known.
  final AccountTransaction? otherSide;

  /// What this period has for people. Null: it is not for them, or of another
  /// period.
  final CoveredExpense? covered;
  final List<Account> accounts;

  /// On the clocks of the user.
  final DateTime now;

  @override
  Widget build(BuildContext context) => StreamBuilder(
    stream: data.planItems,
    builder: (context, items) => _build(context, items.data ?? const []),
  );

  Widget _build(BuildContext context, List<PlanItem> items) {
    final texts = AppLocalizations.of(context);
    final ThemeData(:colorScheme, :textTheme) = Theme.of(context);
    final kind = transaction.isWaiting
        ? texts.transactionToReview
        : transactionKindText(
            texts,
            transaction,
            purpose: purpose,
            isAlone: otherSide == null,
          );

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpace.betweenCards,
        children: [
          for (final (label, value) in [
            (
              texts.entryKind,
              switch (transaction.assignment) {
                PaymentPaid(:final itemId) || EventSpend(:final itemId)
                    when items.isNotEmpty =>
                  '$kind: ${potName(texts, items, itemId)}',
                _ => kind,
              },
            ),
            if (purpose case ToSavings(:final splits))
              for (final split in splits)
                (
                  texts.transactionSavedIn(
                    targetName(texts, items, split.target),
                  ),
                  moneyText(context, split.amount),
                ),
            (texts.transactionSource, sourcesText(texts, transaction.sources)),
            if (covered case CoveredExpense(:final byLine, :final byReserve)
                when byLine.minor > 0 || byReserve.minor > 0)
              (
                texts.transactionCovered,
                [
                  if (byLine.minor > 0)
                    texts.reserveByLine(moneyText(context, byLine)),
                  if (byReserve.minor > 0)
                    texts.reserveByReserve(moneyText(context, byReserve)),
                ].join(', '),
              ),
          ])
            if (value != null)
              EndLine(
                label: label,
                style: textTheme.bodyMedium!.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
                end: WholeWords(value, style: textTheme.bodyLarge!),
              ),
          if (otherSide case final otherSide?)
            EndLine(
              label: texts.transferOtherSide,
              style: textTheme.bodyMedium!.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
              end: TransferRoute(
                route: routeOf(texts, accounts, transaction, otherSide),
                day: dayText(context, otherSide.occurredOn, today: dayOf(now)),
                style: textTheme.bodyLarge!,
              ),
            ),
        ],
      ),
    );
  }
}

/// Both real amounts and the rate that they make.
class _ExchangeCard extends StatelessWidget {
  const _ExchangeCard({required this.amounts});

  final ExchangeAmounts amounts;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final style = Theme.of(context).textTheme.bodyLarge!;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpace.betweenCards,
        children: [
          for (final (label, amount) in [
            (texts.exchangeGave, amounts.from),
            (texts.exchangeReceived, amounts.to),
          ])
            AmountLine(
              label: currencyLabel(label, amount.currency),
              amount: amount,
              style: style,
              amountStyle: style.copyWith(fontWeight: FontWeight.w700),
            ),
          RateLine(amounts: amounts),
        ],
      ),
    );
  }
}

/// Where the money of a credit to the savings is from.
class _Origin extends StatelessWidget {
  const _Origin({
    required this.origin,
    required this.canChange,
    required this.onChange,
  });

  /// Null: the user has not said it.
  final MoneyOrigin? origin;

  final bool canChange;

  /// Null without a connection.
  final VoidCallback? onChange;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final ThemeData(:colorScheme, :textTheme) = Theme.of(context);
    final action = origin == null ? texts.originSay : texts.originChange;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpace.inline,
        children: [
          EndLine(
            label: texts.originRow,
            style: textTheme.bodyMedium!.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
            end: Text(switch (origin) {
              null => texts.originUnsaid,
              MoneyOrigin.own => texts.originRowOwn,
              MoneyOrigin.outside => texts.originRowOutside,
            }, style: textTheme.bodyLarge),
          ),
          if (canChange)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton(
                onPressed: onChange,
                child: Text(
                  action,
                  semanticsLabel: '$action: ${texts.originRow}',
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _History extends StatelessWidget {
  const _History({
    required this.transaction,
    required this.changes,
    required this.rates,
    required this.accounts,
    required this.now,
    required this.timeZone,
  });

  final AccountTransaction transaction;

  /// The last one first.
  final List<TransactionChange> changes;

  /// Of its exchange, the last one first.
  final List<ExchangeChange> rates;
  final List<Account> accounts;

  /// On the clocks of [timeZone].
  final DateTime now;
  final String timeZone;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    String moment(DateTime at) =>
        dayAndTimeText(texts, inTimeZone(at, timeZone), now);

    RoadEvent rateEvent(
      DateTime at,
      ({String was, String became, String? unit}) change,
    ) => RoadEvent(
      title: [texts.exchangeRateChanged, ?change.unit].join(', '),
      time: moment(at),
      change: (was: change.was, became: change.became),
    );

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
            // Each comes with a change of an amount, here or on the other side.
            for (final (:at, :was, :became) in rates)
              rateEvent(at, rateChange(context, was, became)),
            for (final event in changes)
              switch (event) {
                AmountChange(:final at, :final was, :final became) => RoadEvent(
                  title: texts.transactionAmountChanged,
                  time: moment(at),
                  change: (
                    was: moneyText(context, was),
                    became: moneyText(context, became),
                  ),
                ),
                AccountChange(:final at, :final was, :final became) =>
                  RoadEvent(
                    title: texts.transactionAccountChanged,
                    time: moment(at),
                    change: (
                      was: _nameOf(texts, accounts, was),
                      became: _nameOf(texts, accounts, became),
                    ),
                  ),
                MomentChange(:final at, :final was, :final became) => RoadEvent(
                  title: texts.transactionMomentChanged,
                  time: moment(at),
                  change: (was: moment(was), became: moment(became)),
                ),
                DayChange(:final at, :final was, :final became) => RoadEvent(
                  title: texts.transactionMomentChanged,
                  time: moment(at),
                  change: (
                    was: dayText(context, was, today: dayOf(now)),
                    became: dayText(context, became, today: dayOf(now)),
                  ),
                ),
                AssignmentChange(:final at, :final was, :final became) =>
                  RoadEvent(
                    title: texts.transactionPurposeChanged,
                    time: moment(at),
                    change: (
                      was: purposeText(texts, transaction, was),
                      became: purposeText(texts, transaction, became),
                    ),
                  ),
              },
            RoadEvent(
              title: texts.transactionRecorded,
              time: sourceText(texts, transaction.source),
            ),
          ],
        ),
      ],
    );
  }
}
