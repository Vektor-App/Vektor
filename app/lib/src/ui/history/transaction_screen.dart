import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/account.dart';
import '../../local/account_transaction.dart';
import '../../local/time_zone.dart';
import '../../local/transfer.dart';
import '../../local/user_data.dart';
import '../app_card.dart';
import '../assign/assign_screen.dart';
import '../assign/assign_subject.dart';
import '../assign/taken_card.dart';
import '../day_text.dart';
import '../entry/moment_field.dart';
import '../feed/can_spend.dart';
import '../feed/feed_notes.dart';
import '../money_text.dart';
import '../payout/confirmed_payout_screen.dart';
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

  /// Of the account.
  final Currency currency;

  /// Of the user.
  final String timeZone;
  final String id;

  /// It was opened from `SplitScreen`, which asks where the money is from: here
  /// the answer is only shown.
  final bool isOverSplit;

  void _handleEdit(BuildContext context, AccountTransaction transaction) =>
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => EditTransactionScreen(
            data: data,
            currency: currency,
            timeZone: timeZone,
            transaction: transaction,
          ),
        ),
      );

  Future<void> _handleDelete(
    BuildContext context,
    AccountTransaction transaction,
    AccountTransaction? otherSide,
  ) async {
    final navigator = Navigator.of(context);
    final isDeleted = await navigator.push(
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
    if (isDeleted == true && context.mounted) navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);

    return StreamBuilder(
      stream: data.reviewItems,
      builder: (_, items) => HistoryBuilder(
        data: data,
        timeZone: timeZone,
        title: texts.entryTransaction,
        builder: (_, shown, all) => StreamBuilder(
          stream: data.transfers,
          builder: (context, transfers) {
            final scheme = Theme.of(context).colorScheme;
            final transaction = all
                .where((transaction) => transaction.id == id)
                .firstOrNull;

            if (transaction == null) {
              return TransactionGone(title: texts.entryTransaction);
            }

            final otherSide = transaction.otherSideIn(all);
            final isDeletedWhole = transaction.canDeleteTransfer(otherSide);
            final transfer = transferOf(
              transfers.data ?? const [],
              transaction,
            );
            final purpose = transfer?.assignment;
            final otherAccount = otherAccountName(
              transaction,
              all,
              shown.accounts,
            );
            final debit = transaction.minor < 0 ? transaction : otherSide;
            final reviewItems = (items.data ?? const []).where(
              (item) => item.transactionId == id,
            );
            final wasInReview = reviewItems.isNotEmpty;
            final waitingItem = reviewItems
                .where((item) => item.isWaiting)
                .firstOrNull;

            final isClosed = isOfClosedGoal(
              purpose ?? debit?.assignment,
              shown.feed,
            );

            return ScreenLayout(
              header: BackHeader(title: texts.entryTransaction),
              actions: [
                if (transaction.canBeCorrected && !isClosed)
                  MainButton(
                    label: texts.transactionEdit,
                    onPressed: () => _handleEdit(context, transaction),
                  ),
                if ((transaction.canBeCorrected || isDeletedWhole) && !isClosed)
                  TextButton(
                    onPressed: () =>
                        _handleDelete(context, transaction, otherSide),
                    style: controlStyle(scheme, content: scheme.error),
                    child: Text(texts.deleteAction),
                  ),
              ],
              children: [
                if (shown.offlineSince != null) OfflineMark(shown: shown),
                TransactionSummary(
                  transaction: transaction,
                  accountName: _nameOf(
                    texts,
                    shown.accounts,
                    transaction.accountId,
                  ),
                  otherAccount: otherAccount,
                  purpose: purpose,
                  currency: currency,
                  now: shown.now,
                  timeZone: timeZone,
                ),
                _Facts(
                  transaction: transaction,
                  purpose: purpose,
                  otherSide: otherSide,
                  accounts: shown.accounts,
                  now: shown.now,
                ),
                JoinedRecords(
                  key: const ValueKey('joined'),
                  data: data,
                  transaction: transaction,
                  accounts: shown.accounts,
                  currency: currency,
                  now: shown.now,
                  timeZone: timeZone,
                  isOffline: shown.offlineSince != null,
                  isWaiting: (id) => (items.data ?? const []).any(
                    (item) => item.isWaiting && item.transactionId == id,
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
                    onChange: shown.offlineSince != null || shown.feed == null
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
                if (debit != null)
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
                if (transfers.hasData && !isClosed)
                  _ChangePurpose(
                    data: data,
                    subject: (items) => AssignSubject(
                      data: data,
                      currency: currency,
                      timeZone: timeZone,
                      transaction: transaction,
                      transfer: transfer,
                      all: all,
                      items: items,
                      shown: shown,
                      itemId: waitingItem?.id,
                    ),
                    isOffline: shown.offlineSince != null,
                  ),
                if (wasInReview &&
                    (transaction.isWaiting ||
                        canUndoReview(transaction, transfer)))
                  BackToReview(
                    key: const ValueKey('review'),
                    data: data,
                    transaction: transaction,
                    transfer: transfer,
                    currency: currency,
                    isOffline: shown.offlineSince != null,
                  ),
                if (isClosed)
                  WarningBlock(
                    tone: Tone.info,
                    title: texts.spentClosed,
                    text: texts.spentClosedText,
                  )
                else if (transaction.assignment case Payout(:final payoutId))
                  _PayoutLock(
                    data: data,
                    currency: currency,
                    timeZone: timeZone,
                    payoutId: payoutId,
                  )
                else if (!transaction.canBeCorrected)
                  WarningBlock(
                    tone: Tone.info,
                    title: isDeletedWhole
                        ? purpose is ToSavings &&
                                  transfer != null &&
                                  isAlone(transfer)
                              // The source can be.
                              ? texts.depositLocked
                              : texts.transferLocked
                        : texts.transactionLocked,
                    text: isDeletedWhole
                        ? otherSide == null
                              ? isTaken(purpose)
                                    ? texts.spentLocked
                                    : purpose is ToSavings &&
                                          transfer != null &&
                                          isAlone(transfer) &&
                                          originOf(transfer) != MoneyOrigin.own
                                    ? texts.transactionOutsideLocked
                                    : texts.transferLockedAlone
                              : texts.transferLockedText
                        : transactionLockText(texts, transaction),
                  ),
                StreamBuilder(
                  stream: data.transactionChanges,
                  builder: (_, changes) => _History(
                    transaction: transaction,
                    changes: changesOf(changes.data ?? const [], id),
                    accounts: shown.accounts,
                    now: shown.now,
                    timeZone: timeZone,
                  ),
                ),
              ],
            );
          },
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
  final AssignSubject Function(List<PlanItem> items) subject;
  final bool isOffline;

  @override
  Widget build(BuildContext context) => StreamBuilder(
    stream: data.planItems,
    builder: (context, items) {
      final texts = AppLocalizations.of(context);
      final subject = this.subject(items.data ?? const []);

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
                  onPressed: isOffline || !items.hasData
                      ? null
                      : () => openAssign(context, subject),
                ),
                if (isOffline) ButtonNote(texts.connectionNeeded),
              ],
            );
    },
  );
}

/// Where a payout is corrected: on its page, while its period is open.
class _PayoutLock extends StatelessWidget {
  const _PayoutLock({
    required this.data,
    required this.currency,
    required this.timeZone,
    required this.payoutId,
  });

  final UserData data;
  final Currency currency;
  final String timeZone;
  final String payoutId;

  @override
  Widget build(BuildContext context) => StreamBuilder(
    stream: data.periods,
    builder: (context, periods) {
      final texts = AppLocalizations.of(context);
      final period = periods.data
          ?.where((period) => period.payoutId == payoutId)
          .firstOrNull;
      final isOpen = period != null && period.end == null;

      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpace.betweenCards,
        children: [
          WarningBlock(
            tone: Tone.info,
            title: texts.transactionLocked,
            text: period == null
                ? texts.transactionLockedPayout
                : isOpen
                ? texts.transactionLockedPayoutOpen
                : texts.transactionLockedPayoutClosed,
          ),
          if (isOpen)
            SecondaryButton(
              label: texts.payoutOpen,
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => ConfirmedPayoutScreen(
                    data: data,
                    currency: currency,
                    timeZone: timeZone,
                  ),
                ),
              ),
            ),
        ],
      );
    },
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
    required this.transaction,
    required this.purpose,
    required this.otherSide,
    required this.accounts,
    required this.now,
  });

  final AccountTransaction transaction;

  /// Of its transfer.
  final Assignment? purpose;

  /// Of a transfer. Null when it is not known.
  final AccountTransaction? otherSide;
  final List<Account> accounts;

  /// On the clocks of the user.
  final DateTime now;

  @override
  Widget build(BuildContext context) {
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
            (texts.entryKind, kind),
            (texts.transactionSource, sourcesText(texts, transaction.sources)),
          ])
            if (value != null)
              EndLine(
                label: label,
                style: textTheme.bodyMedium!.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
                end: Text(value, style: textTheme.bodyLarge),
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
    required this.accounts,
    required this.now,
    required this.timeZone,
  });

  final AccountTransaction transaction;

  /// The last one first.
  final List<TransactionChange> changes;
  final List<Account> accounts;

  /// On the clocks of [timeZone].
  final DateTime now;
  final String timeZone;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    String moment(DateTime at) =>
        dayAndTimeText(texts, inTimeZone(at, timeZone), now);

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
