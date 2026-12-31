import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/account.dart';
import '../../local/account_transaction.dart';
import '../../local/duplicate.dart';
import '../../local/savings_event.dart';
import '../../local/settings.dart';
import '../../local/transfer.dart';
import '../../local/transfer_rule.dart';
import '../../local/user_data.dart';
import '../app_card.dart';
import '../assign/cancel_withdrawal_screen.dart';
import '../command_form.dart';
import '../done_message.dart';
import '../entry/closed_period.dart';
import '../exchange/exchange_builder.dart';
import '../exchange/exchange_text.dart';
import '../module_off_block.dart';
import '../feed/feed_builder.dart';
import '../feed/feed_notes.dart';
import '../payout/payout_data_builder.dart';
import '../screen_layout.dart';
import '../seen_whole.dart';
import '../tone.dart';
import '../warning_block.dart';
import '../review/review_card.dart';
import '../savings/pot_screen.dart';
import '../savings/rule_text.dart';
import '../savings/rules_screen.dart';
import '../savings/savings_text.dart';
import '../savings/savings_used.dart';
import 'balance_effect.dart';
import 'cancel_assignment_screen.dart';
import 'correction_effect.dart';
import 'joined_records.dart';
import 'transaction_gone.dart';
import 'transaction_summary.dart';
import 'transaction_text.dart';

/// Asks before a transaction is deleted, or a whole transfer. Closes with true
/// when it is, with false when a merged one was taken apart instead.
class DeleteTransactionScreen extends StatefulWidget {
  const DeleteTransactionScreen({
    required this.data,
    required this.currency,
    required this.timeZone,
    required this.transaction,
    this.otherSide,
    super.key,
  });

  final UserData data;

  /// Of the account.
  final Currency currency;

  /// Of the user.
  final String timeZone;

  /// As it was when the screen was opened.
  final AccountTransaction transaction;

  /// When it is a transfer or an exchange with both sides.
  final AccountTransaction? otherSide;

  @override
  State<DeleteTransactionScreen> createState() =>
      _DeleteTransactionScreenState();
}

class _DeleteTransactionScreenState extends State<DeleteTransactionScreen> {
  /// The last one that was sent: a deletion, or a record is taken apart.
  Command? _sent;

  /// What the screen has shown when it was sent. The answer comes after the new
  /// data, where the transaction is not there any more.
  _Shown? _sentWith;

  Future<void> _send(Command command, _Shown shown) async {
    _sent = command;
    _sentWith = shown;

    try {
      await widget.data.submit(command);
    } on Exception {
      if (mounted) setState(() => _sentWith = null);
      rethrow;
    }
  }

  /// Takes back what the transfer has set aside or spent.
  Future<void> _handleCancel(PayoutData data, Assignment assignment) async {
    final DeleteTransactionScreen(:currency, :timeZone, :transaction) = widget;
    final messenger = ScaffoldMessenger.of(context);
    final taken = takenOf(data.savingsEvents, data.transfers)
        .where(
          (event) => {
            transaction.id,
            transaction.otherSideIn(data.transactions)?.id,
          }.contains(event.transactionId),
        )
        .firstOrNull;
    final changed = await Navigator.of(context).push<Object>(
      MaterialPageRoute<Object>(
        builder: (_) => taken == null
            ? CancelAssignmentScreen(
                data: widget.data,
                currency: currency,
                timeZone: timeZone,
                transaction: transaction,
                assignment: assignment,
              )
            : CancelWithdrawalScreen(
                data: widget.data,
                currency: currency,
                timeZone: timeZone,
                taken: taken,
              ),
      ),
    );

    // The other screen says it by itself.
    if (changed is String) {
      messenger.showSnackBar(SnackBar(content: Text(changed)));
    }
  }

  void _handleDone() {
    final transaction = widget.transaction;

    if (_sent is! Unmerge) return Navigator.of(context).pop(true);

    closeWith(
      context,
      AppLocalizations.of(context).duplicateKept(
        signedText(
          context,
          Money(transaction.minor, widget.currency),
          showsCode: _sentWith!.settings.showsCode(widget.currency, null),
        ),
      ),
      false,
    );
  }

  @override
  Widget build(BuildContext context) => StreamBuilder(
    stream: widget.data.records,
    builder: (_, records) => StreamBuilder(
      stream: widget.data.allAccounts,
      builder: (_, accounts) => StreamBuilder(
        stream: widget.data.transactionChanges,
        builder: (_, changes) => _Settings(
          data: widget.data,
          timeZone: widget.timeZone,
          builder: (context, settings, data) {
            final texts = AppLocalizations.of(context);
            if (_sentWith case final sent?) {
              return _buildForm(context, sent, settings ?? sent.settings);
            }

            // What the deletion changes is not known without all of them.
            if ((data, records.data, accounts.data, changes.data, settings)
                case (
                  final data?,
                  final records?,
                  final accounts?,
                  final changes?,
                  final settings?,
                )) {
              final isHidden = settings.hides(widget.currency);
              final current = isHidden
                  ? widget.transaction
                  : data.transactions
                        .where((other) => other.id == widget.transaction.id)
                        .firstOrNull;

              // By another device, or by this one, and the answer was lost.
              if (current == null) {
                return TransactionGone(
                  title: texts.transactionDeleteTitle,
                  isByThis: _sent is DeleteTransaction,
                );
              }

              return _buildForm(context, (
                data: data,
                records: records,
                accounts: accounts,
                settings: settings,
                changes: changesOf(changes, current.id),
                transaction: current,
                // With the module off it is not known any more, but the last
                // command can still be sent again.
                otherSide:
                    current.otherSideIn(data.transactions) ??
                    (settings.hasSecondCurrency ? null : widget.otherSide),
              ), settings);
            }

            return ScreenLayout(
              header: BackHeader(title: texts.transactionDeleteTitle),
              children: [AppCard(child: Text(texts.devicesLoading))],
            );
          },
        ),
      ),
    ),
  );

  Widget _buildForm(BuildContext context, _Shown form, Settings now) {
    final texts = AppLocalizations.of(context);
    final (
      :data,
      :records,
      :accounts,
      :settings,
      :changes,
      :transaction,
      :otherSide,
    ) = form;
    final DeleteTransactionScreen(:currency, :timeZone) = widget;
    final shown = data.shown;
    final sides = [transaction, ?otherSide];
    // Those of an exchange differ.
    Currency currencyOf(AccountTransaction side) =>
        settings.currencyOf(
          accounts.where((account) => account.id == side.accountId).firstOrNull,
        ) ??
        currency;
    final purpose =
        transferOf(data.transfers, transaction)?.assignment ??
        transaction.assignment ??
        changes.whereType<AssignmentChange>().firstOrNull?.became;
    // From a savings pot, also when it is a transfer that has one side.
    final isPurchase = otherSide == null && isTaken(purpose);
    // To one, but not from an own account, as far as it is known.
    final isGift =
        otherSide == null &&
        transaction.minor > 0 &&
        purpose is ToSavings &&
        purpose.from != MoneyOrigin.own;
    // Until the bank has posted both, each side goes alone.
    final isPart = otherSide != null && sides.any((side) => side.isHold);
    final gone = isPart ? [transaction] : sides;
    final merged = [
      for (final record in records)
        if (!record.row.isGone &&
            gone.any((side) => side.id == record.row.mergedInto))
          record,
    ];
    final effect =
        isPart ||
            countsLater(
              transaction,
              purpose,
              accounts: accounts,
              changes: changes,
            )
        ? const CorrectionEffect()
        : correctionEffect(
            context,
            data,
            currency: currency,
            timeZone: timeZone,
            transaction: transaction,
            otherSide: otherSide,
            purpose: purpose,
            to: null,
          );
    final isUsed = effect.used.isNotEmpty;
    final isExchange = purpose is Exchange;
    final isHidden = now.hides(currency);
    final isOff = isHidden || isExchange && !now.hasSecondCurrency;
    // The module is on, and that side waits as a possible duplicate.
    final isSideHidden = isExchange && !isOff && otherSide == null;
    // The server leaves the savings to the user then.
    final isSaved = isPart && (purpose is ToSavings || isTaken(purpose));
    final undoFirst = isTaken(purpose)
        ? texts.giveBackFirst
        : texts.cancelFirst;

    Command delete(CommandId id) => DeleteTransaction(
      id,
      transactionId: transaction.id,
      otherSideId: otherSide?.id,
    );
    OtherCommand separate(TransactionRecord record) => (
      label: merged.length == 1
          ? texts.duplicateSeparate
          : texts.duplicateSeparateOf(
              '${sourceText(texts, record.transaction.source)}, '
              '${signedText(context, Money(record.ownMinor, currency), showsCode: now.showsCode(currency, null))}',
            ),
      command: (id) => Unmerge(id, transactionId: record.id),
      isFilled: true,
    );
    final [first, ...others] = [
      for (final record in merged) separate(record),
      (label: texts.deleteAction, command: delete, isFilled: true),
    ];
    final canDelete = !isUsed && !isSaved && !isSideHidden;
    final isBlocked = merged.isEmpty && !canDelete;

    return CommandForm(
      data: widget.data,
      command: isBlocked ? null : first.command,
      missing: isOff
          ? texts.moduleOff(texts.secondCurrency)
          : !isBlocked
          ? null
          : isSaved
          ? undoFirst
          : isSideHidden
          ? texts.transferLocked
          : texts.savingsUsedFirst,
      moduleOff: !isOff
          ? null
          : [
              if (shown.offlineSince != null) OfflineMark(shown: shown),
              if (isHidden)
                SecondCurrencyOff(data: widget.data)
              else ...[
                TransactionSummary(
                  transaction: transaction,
                  accountName: accountName(
                    texts,
                    accounts,
                    transaction.accountId,
                  ),
                  otherAccount: null,
                  purpose: purpose,
                  currency: currency,
                  now: shown.now,
                  timeZone: timeZone,
                ),
                ModuleOffBlock(
                  data: widget.data,
                  title: texts.exchangeModuleOff,
                ),
              ],
            ],
      send: (command) => _send(command, form),
      header: (_) => BackHeader(
        title: transaction.isTransfer && !isPurchase && !isGift && !isPart
            ? texts.transferDeleteTitle
            : isExchange && !isPart
            ? texts.exchangeDeleteTitle
            : texts.transactionDeleteTitle,
      ),
      // Another device has joined it, and this one does not know it yet.
      fieldErrors: {'otherSideId': texts.transferChanged},
      finalRefusal: (error) => _refusal(texts, form, purpose, error),
      label: first.label,
      runningLabel: merged.isEmpty ? texts.deleteRunning : texts.saving,
      isDestructive: merged.isEmpty,
      others: [
        for (final other in others)
          if (!isOff && (canDelete || other.label != texts.deleteAction)) other,
      ],
      destructiveOther: texts.deleteAction,
      onDone: _handleDone,
      secondary: ({required mayBeApplied}) => TextButton(
        onPressed: mayBeApplied ? null : () => Navigator.of(context).pop(),
        child: Text(texts.endDeviceKeep),
      ),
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
                text: texts.transferChangedText,
              ),
            ),
          ),
        for (final side in gone)
          TransactionSummary(
            transaction: side,
            accountName: accountName(texts, accounts, side.accountId),
            otherAccount: otherAccountName(side, sides, accounts),
            purpose: purpose,
            currency: currencyOf(side),
            showsCode: now.showsCode(currencyOf(side), purpose),
            now: shown.now,
            timeZone: timeZone,
          ),
        if (isSideHidden) ExchangeSideHidden(data: widget.data),
        if (canDelete)
          BalanceEffect(
            shown: shown,
            timeZone: timeZone,
            was: [
              for (final side in gone)
                placeOf(side, currencyOf(side), timeZone),
            ],
            becomes: const [],
            effect: effect,
            title: merged.isEmpty ? null : texts.deleteIf,
          ),
        if (isUsed) _usedBlock(effect.used, shown.feed?.savings),
        if (canDelete &&
            gone.any((side) => isInClosedPeriod(shown.feed, side.occurredOn)))
          ClosedPeriodNote(correctsReserve: effect.correctsReserve),
        // This device cannot count how.
        if (!isPart &&
            effect.lines.isEmpty &&
            !isUsed &&
            (purpose is ToSavings || isTaken(purpose)))
          WarningBlock(tone: Tone.warn, title: texts.transferDeleteSaved),
        if (merged.isNotEmpty)
          WarningBlock(
            tone: Tone.info,
            title: texts.deleteJoined(merged.length + gone.length),
            text: texts.deleteJoinedText,
          ),
        if (isSaved && purpose != null)
          _savedBlock(texts, data, purpose)
        else if (canDelete)
          WarningBlock(
            tone: Tone.warn,
            title: merged.isNotEmpty
                ? texts.deleteAllText
                : gone.length == 1
                ? texts.transactionDeleteText
                : texts.transferDeleteBoth,
            text: _whatFollows(texts, transaction, otherSide),
          ),
        if (otherSide != null && !isPart && !isExchange)
          _RuleNote(
            data: widget.data,
            shown: shown,
            currency: currency,
            timeZone: timeZone,
            debit: transaction.minor < 0 ? transaction : otherSide,
            credit: transaction.minor < 0 ? otherSide : transaction,
          ),
      ],
    );
  }

  /// Null: the usual text says all.
  String? _whatFollows(
    AppLocalizations texts,
    AccountTransaction transaction,
    AccountTransaction? otherSide,
  ) {
    if (otherSide != null && (transaction.isHold || otherSide.isHold)) {
      return otherSide.isHold ? texts.deletePostedSide : texts.deleteHoldSide;
    }

    return transaction.assignment is Exchange
        ? null
        : otherSide != null
        ? texts.transferDeleteApart
        : transaction.isHold
        ? texts.deleteHold
        : transaction.kind == TransactionKind.discrepancy
        ? texts.deleteUnknown
        : null;
  }

  Widget _usedBlock(Object? ids, List<SavingsView>? savings) =>
      SavingsUsedBlock(
        data: widget.data,
        ids: ids,
        savings: savings,
        onOpen: (itemId) => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => PotScreen(
              data: widget.data,
              currency: widget.currency,
              timeZone: widget.timeZone,
              itemId: itemId,
            ),
          ),
        ),
      );

  /// Of a transfer with a hold: each side goes alone, its savings do not.
  Widget _savedBlock(
    AppLocalizations texts,
    PayoutData data,
    Assignment purpose,
  ) => WarningBlock(
    tone: Tone.warn,
    title: texts.deleteSavedTitle,
    text: [
      isTaken(purpose) ? texts.giveBackFirst : texts.cancelFirst,
      texts.deleteThenOneSide,
    ].join(' '),
    actions: [
      TextButton(
        onPressed: data.shown.offlineSince != null
            ? null
            : () => _handleCancel(data, purpose),
        child: Text(switch (purpose) {
          FromGoal() => texts.spendUndo,
          FromCushion() => texts.withdrawalCancel,
          _ => texts.byRuleUndo,
        }),
      ),
    ],
  );

  /// Null: another try can help.
  Widget? _refusal(
    AppLocalizations texts,
    _Shown form,
    Assignment? purpose,
    DomainError error,
  ) => switch (error.code) {
    DomainErrorCode.savingsUsed => _usedBlock(
      error.params['list'],
      form.data.shown.feed?.savings,
    ),
    // Another device has set the money aside, this one does not know it yet.
    DomainErrorCode.invalidPayload
        when error.params['field'] == 'payload.transactionId' &&
            _sent is DeleteTransaction &&
            [form.transaction, ?form.otherSide].any((side) => side.isHold) =>
      Semantics(
        liveRegion: true,
        child: WarningBlock(
          tone: Tone.bad,
          title: texts.deleteSavedTitle,
          text: '${texts.cancelFirst} ${texts.deleteThenOneSide}',
        ),
      ),
    DomainErrorCode.payoutLinked => Semantics(
      liveRegion: true,
      child: WarningBlock(
        tone: Tone.bad,
        title: texts.payoutLockedTitle,
        text: texts.payoutLockedText,
      ),
    ),
    _ when _sent is Unmerge => unmergeRefusal(
      context,
      error.code,
      Money(form.transaction.minor, widget.currency),
      showsCode: form.settings.showsCode(widget.currency, null),
    ),
    _ => null,
  };
}

typedef _Shown = ({
  PayoutData data,
  List<TransactionRecord> records,

  /// Also those of the archive.
  List<Account> accounts,
  Settings settings,

  /// Of the [transaction], the last one first.
  List<TransactionChange> changes,
  AccountTransaction transaction,
  AccountTransaction? otherSide,
});

/// The plan and the settings, each null until it is read.
class _Settings extends StatelessWidget {
  const _Settings({
    required this.data,
    required this.timeZone,
    required this.builder,
  });

  final UserData data;
  final String timeZone;
  final Widget Function(
    BuildContext context,
    Settings? settings,
    PayoutData? data,
  )
  builder;

  @override
  Widget build(BuildContext context) => StreamBuilder(
    stream: data.settings,
    builder: (_, settings) => PayoutDataBuilder(
      data: data,
      timeZone: timeZone,
      builder: (context, shown) => builder(context, settings.data, shown),
    ),
  );
}

/// A rule would join the two again. Nothing when there is none.
class _RuleNote extends StatelessWidget {
  const _RuleNote({
    required this.data,
    required this.shown,
    required this.currency,
    required this.timeZone,
    required this.debit,
    required this.credit,
  });

  final UserData data;
  final FeedData shown;

  /// Of both accounts.
  final Currency currency;
  final String timeZone;
  final AccountTransaction debit;
  final AccountTransaction credit;

  @override
  Widget build(BuildContext context) => StreamBuilder(
    stream: data.transferRules,
    builder: (context, rules) {
      final texts = AppLocalizations.of(context);
      final isPrimary = shown.accounts.any(
        (account) => account.id == credit.accountId && account.isPrimary,
      );
      final rule = ruleFor(
        [
          // The others join nothing.
          if (isPrimary)
            for (final rule in rules.data ?? const <TransferRule>[])
              if (ruleIdleText(texts, rule, shown) == null) rule,
        ],
        minor: credit.minor,
        fromId: debit.accountId,
        toId: credit.accountId,
      );
      if (rule == null) return const SizedBox.shrink();

      return WarningBlock(
        tone: Tone.info,
        title: texts.transferDeleteRule,
        text: texts.transferDeleteRuleText,
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => RulesScreen(
                  data: data,
                  currency: currency,
                  timeZone: timeZone,
                ),
              ),
            ),
            child: Text(texts.transferDeleteRuleOpen),
          ),
        ],
      );
    },
  );
}
