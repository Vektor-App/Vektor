import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/account_transaction.dart';
import '../../local/duplicate.dart';
import '../../local/transfer.dart';
import '../../local/transfer_rule.dart';
import '../../local/user_data.dart';
import '../command_form.dart';
import '../done_message.dart';
import '../entry/closed_period.dart';
import '../feed/feed_builder.dart';
import '../payout/payout_data_builder.dart';
import '../screen_layout.dart';
import '../seen_whole.dart';
import '../tone.dart';
import '../warning_block.dart';
import '../review/review_card.dart';
import '../savings/rule_text.dart';
import '../savings/rules_screen.dart';
import '../savings/savings_text.dart';
import '../savings/savings_used.dart';
import 'balance_effect.dart';
import 'correction_effect.dart';
import 'joined_records.dart';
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

  /// When it is a transfer with both sides.
  final AccountTransaction? otherSide;

  @override
  State<DeleteTransactionScreen> createState() =>
      _DeleteTransactionScreenState();
}

class _DeleteTransactionScreenState extends State<DeleteTransactionScreen> {
  /// The last one that was sent: a deletion, or a record is taken apart.
  Command? _sent;

  void _handleDone() {
    final transaction = widget.transaction;

    if (_sent is! Unmerge) return Navigator.of(context).pop(true);

    closeWith(
      context,
      AppLocalizations.of(context).duplicateKept(
        signedText(context, Money(transaction.minor, widget.currency)),
      ),
      false,
    );
  }

  @override
  Widget build(BuildContext context) => StreamBuilder(
    stream: widget.data.records,
    builder: (_, records) => StreamBuilder(
      stream: widget.data.transactionChanges,
      builder: (_, changes) => PayoutDataBuilder(
        data: widget.data,
        timeZone: widget.timeZone,
        builder: (context, data) {
          final list = data?.transactions ?? const [];
          // After the deletion they are not there any more.
          final current =
              list
                  .where((other) => other.id == widget.transaction.id)
                  .firstOrNull ??
              widget.transaction;

          return _buildForm(
            context,
            data,
            records.data ?? const [],
            current,
            current.otherSideIn(list) ?? widget.otherSide,
            changesOf(changes.data ?? const [], current.id),
          );
        },
      ),
    ),
  );

  /// [changes] are those of [transaction], the last one first.
  Widget _buildForm(
    BuildContext context,
    PayoutData? data,
    List<TransactionRecord> records,
    AccountTransaction transaction,
    AccountTransaction? otherSide,
    List<TransactionChange> changes,
  ) {
    final texts = AppLocalizations.of(context);
    final DeleteTransactionScreen(:currency, :timeZone) = widget;
    final shown = data?.shown;
    final sides = [transaction, ?otherSide];
    final purpose =
        transferOf(data?.transfers ?? const [], transaction)?.assignment ??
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
    final effect = data == null || isPart
        ? noEffect
        : correctionEffect(
            context,
            data,
            timeZone: timeZone,
            transaction: transaction,
            otherSide: otherSide,
            purpose: purpose,
            amount: null,
            day: transaction.occurredOn,
          );
    final isUsed = effect.used.isNotEmpty;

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
              '${signedText(context, Money(record.ownMinor, currency))}',
            ),
      command: (id) => Unmerge(id, transactionId: record.id),
      isFilled: true,
    );
    final [first, ...others] = [
      for (final record in merged) separate(record),
      (label: texts.deleteAction, command: delete, isFilled: true),
    ];
    final isBlocked = merged.isEmpty && isUsed;

    return CommandForm(
      data: widget.data,
      command: isBlocked ? null : first.command,
      missing: isBlocked ? texts.savingsUsed : null,
      send: (command) {
        _sent = command;

        return widget.data.submit(command);
      },
      header: (_) => BackHeader(
        title: transaction.isTransfer && !isPurchase && !isGift && !isPart
            ? texts.transferDeleteTitle
            : texts.transactionDeleteTitle,
      ),
      // Another device has joined it, and this one does not know it yet.
      fieldErrors: {'otherSideId': texts.transferChanged},
      finalRefusal: (error) => _refusal(texts, shown, transaction, error),
      label: first.label,
      runningLabel: merged.isEmpty ? texts.deleteRunning : texts.saving,
      isDestructive: merged.isEmpty,
      others: [
        for (final other in others)
          if (!isUsed || other.label != texts.deleteAction) other,
      ],
      onDone: _handleDone,
      secondary: ({required mayBeApplied}) => TextButton(
        onPressed: mayBeApplied ? null : () => Navigator.of(context).pop(),
        child: Text(texts.endDeviceKeep),
      ),
      builder: (errorOf, _) => [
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
        if (shown != null) ...[
          for (final side in gone)
            TransactionSummary(
              transaction: side,
              accountName: accountName(texts, shown.accounts, side.accountId),
              otherAccount: otherAccountName(side, sides, shown.accounts),
              purpose: purpose,
              currency: currency,
              now: shown.now,
              timeZone: timeZone,
            ),
          BalanceEffect(
            shown: shown,
            timeZone: timeZone,
            was: [for (final side in gone) placeOf(side, currency, timeZone)],
            becomes: const [],
            effect: effect,
          ),
          if (isUsed)
            SavingsUsedBlock(
              data: widget.data,
              ids: effect.used,
              savings: shown.feed?.savings,
            ),
          if (gone.any((side) => isInClosedPeriod(shown.feed, side.occurredOn)))
            const ClosedPeriodNote(),
        ],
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
        if (!isUsed)
          WarningBlock(
            tone: Tone.warn,
            title: gone.length == 1
                ? texts.transactionDeleteText
                : texts.transferDeleteBoth,
            text: _whatFollows(texts, transaction, otherSide, purpose),
          ),
        if (otherSide != null && !isPart && shown != null)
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
    Assignment? purpose,
  ) {
    if (otherSide != null && (transaction.isHold || otherSide.isHold)) {
      return [
        transaction.isHold ? texts.deleteHoldSide : texts.deletePostedSide,
        if (purpose is ToSavings || isTaken(purpose)) texts.deleteHoldSaved,
      ].join(' ');
    }

    return otherSide != null
        ? texts.transferDeleteApart
        : transaction.isHold
        ? texts.deleteHold
        : transaction.kind == TransactionKind.discrepancy
        ? texts.deleteUnknown
        : null;
  }

  /// Null: another try can help.
  Widget? _refusal(
    AppLocalizations texts,
    FeedData? shown,
    AccountTransaction transaction,
    DomainError error,
  ) => switch (error.code) {
    DomainErrorCode.savingsUsed => SavingsUsedBlock(
      data: widget.data,
      ids: error.params['list'],
      savings: shown?.feed?.savings,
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
      Money(transaction.minor, widget.currency),
    ),
    _ => null,
  };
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
