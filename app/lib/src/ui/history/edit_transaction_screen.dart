import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/account.dart';
import '../../local/account_transaction.dart';
import '../../local/time_zone.dart';
import '../../local/transfer.dart';
import '../../local/user_data.dart';
import '../amount_field.dart';
import '../app_card.dart';
import '../card_columns.dart';
import '../command_form.dart';
import '../done_message.dart';
import '../entry/closed_period.dart';
import '../entry/entry_builder.dart';
import '../entry/moment_field.dart';
import '../exchange/exchange_builder.dart';
import '../feed/can_spend.dart';
import '../feed/feed_builder.dart';
import '../feed/feed_notes.dart';
import '../money_text.dart';
import '../payout/payout_data_builder.dart';
import '../plan/date_field.dart';
import '../plan/reason_field.dart';
import '../savings/pot_screen.dart';
import '../savings/savings_used.dart';
import '../screen_layout.dart';
import '../seen_whole.dart';
import '../sun_block.dart';
import '../theme.dart';
import '../tone.dart';
import '../warning_block.dart';
import 'balance_effect.dart';
import 'cancel_assignment_screen.dart';
import 'correction_effect.dart';
import 'delete_transaction_screen.dart';
import 'transaction_gone.dart';
import 'transaction_summary.dart';
import 'transaction_text.dart';

/// Corrects a transaction. Only what was changed here is sent, so a change of
/// another field on another device stays.
class EditTransactionScreen extends StatefulWidget {
  const EditTransactionScreen({
    required this.data,
    required this.currency,
    required this.timeZone,
    required this.transaction,
    this.otherSide,
    this.canDelete = false,
    super.key,
  });

  final UserData data;

  /// Of the account.
  final Currency currency;

  /// Of the user.
  final String timeZone;

  /// One that can be corrected, as it was when the screen was opened.
  final AccountTransaction transaction;

  /// Of a transfer, which is corrected as a whole.
  final AccountTransaction? otherSide;

  /// Where it was opened from has no "Delete".
  final bool canDelete;

  @override
  State<EditTransactionScreen> createState() => _EditTransactionScreenState();
}

class _EditTransactionScreenState extends State<EditTransactionScreen> {
  late final _was = Money(widget.transaction.minor, widget.currency);
  late final _wasAt = momentOf(widget.transaction, widget.timeZone);
  late final _amount = TextEditingController(
    text: moneyInputText(context, _positive(_was)),
  );

  /// Of a payout.
  final _reason = TextEditingController();

  /// Null until another one is chosen.
  Account? _account;

  /// On the clocks of the user.
  late var _moment = _wasAt;

  @override
  void dispose() {
    _amount.dispose();
    _reason.dispose();
    super.dispose();
  }

  Future<void> _handleDelete(
    AccountTransaction current,
    AccountTransaction? otherSide,
  ) async {
    final EditTransactionScreen(:data, :currency, :timeZone) = widget;
    final isDeleted = await Navigator.of(context).push(
      MaterialPageRoute<bool>(
        builder: (_) => DeleteTransactionScreen(
          data: data,
          currency: currency,
          timeZone: timeZone,
          transaction: current,
          otherSide: otherSide,
        ),
      ),
    );

    if (isDeleted == true && mounted) {
      closeWith(context, AppLocalizations.of(context).transactionDeleted);
    }
  }

  Future<void> _handleCancel(
    AccountTransaction current,
    Assignment assignment,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final text = AppLocalizations.of(context).correctCancelled;
    final EditTransactionScreen(:data, :currency, :timeZone) = widget;
    final changed = await Navigator.of(context).push(
      MaterialPageRoute<String>(
        builder: (_) => CancelAssignmentScreen(
          data: data,
          currency: currency,
          timeZone: timeZone,
          transaction: current,
          assignment: assignment,
        ),
      ),
    );

    if (changed != null) messenger.showSnackBar(SnackBar(content: Text(text)));
  }

  /// The text at the button. Null: another try can help.
  String? _refusalNote(AppLocalizations texts, DomainError error) =>
      switch (error.code) {
        DomainErrorCode.notFound => texts.transactionNotSaved,
        DomainErrorCode.savingsUsed => texts.savingsUsedFirst,
        DomainErrorCode.splitMismatch => texts.cancelFirst,
        DomainErrorCode.closedPeriodsNotRewritten =>
          texts.correctPayoutClosedNote,
        DomainErrorCode.payoutLinked => texts.payoutLockedTitle,
        _ => null,
      };

  /// Null: another try can help.
  Widget? _refusal(AppLocalizations texts, FeedData shown, DomainError error) {
    Widget block(String title, String text) => Semantics(
      liveRegion: true,
      child: WarningBlock(tone: Tone.bad, title: title, text: text),
    );

    return switch (error.code) {
      DomainErrorCode.notFound => block(
        texts.transactionNotSaved,
        texts.transactionNotSavedText,
      ),
      DomainErrorCode.savingsUsed => SavingsUsedBlock(
        data: widget.data,
        ids: error.params['list'],
        savings: shown.feed?.savings,
      ),
      DomainErrorCode.splitMismatch => block(
        texts.transactionNotSaved,
        texts.correctSplitFixed,
      ),
      DomainErrorCode.closedPeriodsNotRewritten => block(
        texts.planClosed,
        texts.correctPayoutClosed,
      ),
      DomainErrorCode.payoutLinked => block(
        texts.transactionNotSaved,
        texts.payoutLockedText,
      ),
      _ => null,
    };
  }

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final EditTransactionScreen(:data, :transaction) = widget;

    return StreamBuilder(
      stream: data.settings,
      builder: (_, settings) => StreamBuilder(
        stream: data.allAccounts,
        builder: (_, accounts) => StreamBuilder(
          stream: data.transactionChanges,
          builder: (_, changes) => PayoutDataBuilder(
            data: data,
            timeZone: widget.timeZone,
            builder: (context, records) {
              // What the correction changes is not known without all of them.
              if ((records, accounts.data, changes.data, settings.data) case (
                final records?,
                final all?,
                final changes?,
                final settings?,
              )) {
                final isHidden = settings.hides(widget.currency);
                final current = isHidden
                    ? transaction
                    : records.transactions
                          .where((other) => other.id == transaction.id)
                          .firstOrNull;

                return current == null
                    ? TransactionGone(title: texts.transactionEdit)
                    : _buildForm(
                        context,
                        records,
                        current,
                        isHidden
                            ? widget.otherSide
                            : current.otherSideIn(records.transactions),
                        all,
                        changes,
                        isHidden: isHidden,
                      );
              }

              return ScreenLayout(
                header: BackHeader(title: texts.transactionEdit),
                children: [AppCard(child: Text(texts.devicesLoading))],
              );
            },
          ),
        ),
      ),
    );
  }

  /// Another device can have changed [current] since the screen was opened.
  Widget _buildForm(
    BuildContext context,
    PayoutData records,
    AccountTransaction current,
    AccountTransaction? otherSide,
    // Also those of the archive.
    List<Account> all,
    List<TransactionChange> changes, {
    // The module of its currency is off (UC-24).
    required bool isHidden,
  }) {
    final texts = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final note = Theme.of(context).textTheme.bodySmall
        ?.copyWith(color: scheme.onSurfaceVariant);
    final EditTransactionScreen(:data, :currency, :timeZone, :transaction) =
        widget;
    final transfer = transferOf(records.transfers, current);
    final purpose = transfer?.assignment ?? current.assignment;
    final isPayout = purpose is Payout;
    final hasOnlyAmount =
        current.correctable(otherSide, purpose) == Correctable.amount;
    // Only the user knows which part is another one.
    final isShared = purpose is ToSavings && purpose.splits.length > 1;

    return EntryBuilder(
      data: data,
      timeZone: timeZone,
      title: texts.transactionEdit,
      chosen: _account,
      ownId: current.accountId,
      builder: (context, shown, account, {required isGone}) {
        final typed = AmountField.parse(_amount.text, currency);
        final hasAmount = typed != null && typed.minor > 0;
        final amount = !hasAmount
            ? _was
            : _was.isNegative
            ? Money(0 - typed.minor, currency)
            : typed;
        final day = dayOf(_moment);
        final time = (hour: _moment.hour, minute: _moment.minute);
        final isOtherDay = day != dayOf(_wasAt);
        final isOtherTime = time != (hour: _wasAt.hour, minute: _wasAt.minute);
        final hasMoved = isOtherDay || isOtherTime;
        final isFuture = hasMoved && _moment.isAfter(shown.now);
        // Also when the transaction is there already: after a lost answer the
        // same command goes again.
        final isOtherAccount =
            _account != null &&
            (account.id != current.accountId ||
                account.id != transaction.accountId);
        final isChanged = amount != _was || hasMoved || isOtherAccount;
        final reason = _reason.text.trim();
        final sides = [current, ?otherSide];

        TransactionPlace nextOf(AccountTransaction side) {
          final place = placeOf(side, currency, timeZone);
          final isThis = side.id == current.id;
          final minor = amount == _was
              ? place.amount.minor
              : isThis
              ? amount.minor
              : -amount.minor;
          // Each side keeps its own time with another day.
          final hasNextTime = isOtherTime && side.occurredAt != null;

          return (
            accountId: isThis ? account.id : place.accountId,
            amount: Money(minor, currency),
            at: hasMoved
                ? atClock(
                    isOtherDay ? day : dayOf(place.at),
                    timeZone,
                    hour: hasNextTime ? time.hour : place.at.hour,
                    minute: hasNextTime ? time.minute : place.at.minute,
                  )
                : place.at,
            isHold: place.isHold,
          );
        }

        final effect =
            !isChanged ||
                countsLater(current, purpose, accounts: all, changes: changes)
            ? const CorrectionEffect()
            : correctionEffect(
                context,
                records,
                currency: currency,
                timeZone: timeZone,
                transaction: current,
                otherSide: otherSide,
                purpose: purpose,
                // The rest stays as it is now, also by another device.
                to: (
                  amount: amount == _was ? null : amount,
                  day: isOtherDay ? day : null,
                ),
              );
        final isUsed = effect.used.isNotEmpty;
        final otherAccount = otherAccountName(current, sides, all);
        final accounts = _accountsFor(shown, all, current, otherSide, transfer);
        final missing = !hasAmount
            ? texts.thresholdMissing
            : isGone
            ? texts.entryAccountMissing
            : isFuture
            ? texts.entryFutureMissing
            : !isChanged
            ? texts.planUnchanged
            : isPayout && reason.isEmpty
            ? texts.planReasonMissing
            : isUsed
            ? texts.savingsUsedFirst
            : effect.isBelowShare
            ? texts.sharesMismatch
            : null;

        return CommandForm(
          data: data,
          command: missing != null
              ? null
              : (id) => EditTransaction(
                  id,
                  transactionId: transaction.id,
                  otherSideId: otherSide?.id,
                  amount: amount == _was ? null : amount,
                  date: isOtherDay ? day : null,
                  time: isOtherTime ? time : null,
                  accountId: isOtherAccount ? account.id : null,
                  reason: isPayout ? reason : null,
                ),
          missing: isHidden ? texts.moduleOff(texts.secondCurrency) : missing,
          moduleOff: isHidden ? [SecondCurrencyOff(data: data)] : null,
          header: (_) => BackHeader(
            title: texts.transactionEdit,
            subtitle: isHidden
                ? null
                : transactionName(
                    texts,
                    current,
                    otherAccount: otherAccount,
                    purpose: purpose,
                  ),
            onBack: () => Navigator.of(context).maybePop(),
          ),
          label: texts.save,
          runningLabel: texts.saving,
          staysAboveKeyboard: true,
          unconfirmedText: texts.transactionUnconfirmed,
          secondary: !widget.canDelete || isHidden
              ? null
              : ({required mayBeApplied}) => TextButton(
                  onPressed: mayBeApplied
                      ? null
                      : () => _handleDelete(current, otherSide),
                  style: controlStyle(scheme, content: scheme.error),
                  child: Text(texts.deleteAction),
                ),
          fieldErrors: {
            'otherSideId': texts.transferChanged,
            'reason': texts.planReasonRefused,
          },
          finalRefusal: (error) => _refusal(texts, shown, error),
          refusalNote: (error) => _refusalNote(texts, error),
          builder: (errorOf, _) => [
            if (shown.offlineSince != null) OfflineMark(shown: shown),
            if (errorOf('otherSideId') != null ||
                otherSide?.id != widget.otherSide?.id)
              SeenWhole(
                child: Semantics(
                  liveRegion: true,
                  child: WarningBlock(
                    tone: Tone.warn,
                    title: texts.transferChanged,
                    text: texts.correctCheck,
                  ),
                ),
              ),
            CardGroup(
              children: [
                if (isShared) ...[
                  TransactionSummary(
                    transaction: current,
                    accountName: account.name,
                    otherAccount: otherAccount,
                    purpose: purpose,
                    currency: currency,
                    now: shown.now,
                    timeZone: timeZone,
                  ),
                  Text(texts.correctSplitFixed, style: note),
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: SecondaryButton(
                      label: texts.byRuleUndo,
                      onPressed: shown.offlineSince != null
                          ? null
                          : () => _handleCancel(current, purpose),
                    ),
                  ),
                ] else
                  SunBlock(
                    child: AmountField(
                      label: account.isPrimary
                          ? texts.entryAmount
                          : currencyLabel(texts.entryAmount, currency),
                      controller: _amount,
                      currency: currency,
                      isLarge: true,
                      hint: amount == _was
                          ? null
                          : texts.transactionWas(
                              moneyText(context, _positive(_was)),
                            ),
                      // It only closes the keyboard, which covers what will change.
                      textInputAction: TextInputAction.done,
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                for (final text in [
                  if (isPayout)
                    texts.correctPayoutNote
                  else if (otherSide != null)
                    isShared
                        ? texts.correctDayBothSides(account.name)
                        : texts.correctBothSides(account.name)
                  else if (!isShared)
                    _was.isNegative
                        ? texts.transactionWrongExpense
                        : texts.transactionWrongIncome,
                  if (hasOnlyAmount && !isPayout) texts.correctUnknownFixed,
                  if (sides.any((side) => side.isMerged))
                    texts.correctAllRecords,
                ])
                  Text(text, style: note),
              ],
            ),
            if (isPayout)
              AppCard(
                child: ReasonField(
                  controller: _reason,
                  error: errorOf('reason'),
                  onChanged: () => setState(() {}),
                ),
              ),
            if (!hasOnlyAmount)
              AppCard(
                child: CardFields(
                  children: [
                    if (accounts == null) ...[
                      EndLine(
                        label: texts.entryAccount,
                        style: Theme.of(context).textTheme.bodyMedium!,
                        end: Text(
                          account.name,
                          style: Theme.of(context).textTheme.bodyLarge,
                        ),
                      ),
                      Text(texts.correctAccountFixed, style: note),
                    ] else
                      AccountField(
                        accounts: accounts,
                        value: account,
                        error: isGone ? texts.entryAccountGone : null,
                        onChanged: (account) =>
                            setState(() => _account = account),
                      ),
                    if (current.occurredAt == null)
                      DateField(
                        label: texts.entryWhen,
                        value: day,
                        today: dayOf(shown.now),
                        error: isFuture ? texts.entryFuture : null,
                        onChanged: (day) => setState(
                          () => _moment = atClock(
                            day,
                            timeZone,
                            hour: 0,
                            minute: 0,
                          ),
                        ),
                      )
                    else
                      MomentField(
                        moment: _moment,
                        now: shown.now,
                        timeZone: timeZone,
                        isFuture: isFuture,
                        onChanged: (moment) => setState(() => _moment = moment),
                      ),
                  ],
                ),
              ),
            if (isUsed)
              SavingsUsedBlock(
                data: data,
                ids: effect.used,
                savings: shown.feed?.savings,
                onOpen: (itemId) => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => PotScreen(
                      data: data,
                      currency: currency,
                      timeZone: timeZone,
                      itemId: itemId,
                    ),
                  ),
                ),
              ),
            if (isChanged && !isFuture && !isGone && !isUsed)
              BalanceEffect(
                shown: shown,
                timeZone: timeZone,
                was: [
                  for (final side in sides) placeOf(side, currency, timeZone),
                ],
                becomes: [for (final side in sides) nextOf(side)],
                effect: effect,
              ),
            if (isInClosedPeriod(shown.feed, current.occurredOn) ||
                isOtherDay && isInClosedPeriod(shown.feed, day))
              ClosedPeriodNote(correctsReserve: effect.correctsReserve),
          ],
        );
      },
    );
  }
}

/// Where the transaction can be. Null: its savings are on its account, so it
/// stays there.
List<Account>? _accountsFor(
  FeedData shown,
  List<Account> all,
  AccountTransaction transaction,
  AccountTransaction? otherSide,
  Transfer? transfer,
) {
  final targets = switch (transfer?.assignment) {
    ToSavings(:final splits) => [for (final split in splits) split.target],
    FromGoal(:final goalId) => [SavingsTarget.goal(goalId)],
    FromCushion() => [SavingsTarget.cushion],
    _ => const <SavingsTarget>[],
  };
  final savings = shown.feed?.savings ?? const <SavingsView>[];
  if (savings.any(
    (view) =>
        view.accountId == transaction.accountId &&
        targets.contains(view.target),
  )) {
    return null;
  }

  final own = all
      .where((account) => account.id == transaction.accountId)
      .firstOrNull;

  return [
    for (final account in shown.accounts)
      if (account.id != otherSide?.accountId &&
          account.id != transfer?.otherAccountId &&
          // The amount stays in its currency.
          (own == null || account.isPrimary == own.isPrimary))
        account,
  ];
}

Money _positive(Money money) =>
    money.isNegative ? Money(0 - money.minor, money.currency) : money;
