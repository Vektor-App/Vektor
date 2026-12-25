import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/account_transaction.dart';
import '../../local/transfer.dart';
import '../../local/transfer_rule.dart';
import '../../local/user_data.dart';
import '../command_form.dart';
import '../entry/closed_period.dart';
import '../feed/feed_builder.dart';
import '../screen_layout.dart';
import '../seen_whole.dart';
import '../tone.dart';
import '../warning_block.dart';
import '../savings/rule_text.dart';
import '../savings/rules_screen.dart';
import '../savings/savings_used.dart';
import 'balance_effect.dart';
import 'transaction_summary.dart';
import 'transaction_text.dart';

/// Asks before a transaction is deleted, or a whole transfer. Closes with true when it is.
class DeleteTransactionScreen extends StatelessWidget {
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

  /// One that can be corrected, as it was when the screen was opened.
  final AccountTransaction transaction;

  /// When it is a transfer with both sides.
  final AccountTransaction? otherSide;

  @override
  Widget build(BuildContext context) => StreamBuilder(
    stream: data.transactions,
    builder: (_, all) => StreamBuilder(
      stream: data.transactionChanges,
      builder: (context, changes) {
        final list = all.data ?? const [];
        // After the deletion they are not there any more.
        final current =
            list.where((other) => other.id == transaction.id).firstOrNull ??
            transaction;

        return _buildForm(
          context,
          current,
          current.otherSideIn(list) ?? otherSide,
          changesOf(changes.data ?? const [], transaction.id),
        );
      },
    ),
  );

  /// [changes] are those of [transaction], the last one first.
  Widget _buildForm(
    BuildContext context,
    AccountTransaction transaction,
    AccountTransaction? otherSide,
    List<TransactionChange> changes,
  ) {
    final texts = AppLocalizations.of(context);
    final sides = [transaction, ?otherSide];
    final purpose = changes.whereType<AssignmentChange>().firstOrNull?.became;
    // From a savings pot, also when it is a transfer that has one side.
    final isPurchase = otherSide == null && isTaken(purpose);
    // To one, but not from an own account, as far as it is known.
    final isGift =
        otherSide == null &&
        transaction.minor > 0 &&
        purpose is ToSavings &&
        purpose.from != MoneyOrigin.own;

    return FeedDataBuilder(
      data: data,
      timeZone: timeZone,
      builder: (context, shown) => CommandForm(
        data: data,
        command: (command) => DeleteTransaction(
          command,
          transactionId: transaction.id,
          otherSideId: otherSide?.id,
        ),
        header: (_) => BackHeader(
          title: transaction.isTransfer && !isPurchase && !isGift
              ? texts.transferDeleteTitle
              : texts.transactionDeleteTitle,
        ),
        // Another device has joined it, and this one does not know it yet.
        fieldErrors: {'otherSideId': texts.transferChanged},
        finalRefusal: (error) => error.code == DomainErrorCode.savingsUsed
            ? SavingsUsedBlock(
                data: data,
                ids: error.params['list'],
                savings: shown?.feed?.savings,
              )
            : null,
        label: texts.deleteAction,
        runningLabel: texts.deleteRunning,
        isDestructive: true,
        onDone: () => Navigator.of(context).pop(true),
        secondary: ({required mayBeApplied}) => TextButton(
          onPressed: mayBeApplied ? null : () => Navigator.of(context).pop(),
          child: Text(texts.endDeviceKeep),
        ),
        builder: (errorOf, _) => [
          if (errorOf('otherSideId') != null ||
              otherSide?.id != this.otherSide?.id)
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
            for (final side in sides)
              TransactionSummary(
                transaction: side,
                accountName:
                    shown.accounts
                        .where((account) => account.id == side.accountId)
                        .firstOrNull
                        ?.name ??
                    texts.transactionNoAccount,
                otherAccount: otherAccountName(side, sides, shown.accounts),
                purpose: purpose,
                currency: currency,
                now: shown.now,
                timeZone: timeZone,
              ),
            BalanceEffect(
              shown: shown,
              timeZone: timeZone,
              was: [for (final side in sides) placeOf(side, currency)],
              becomes: null,
            ),
            if (sides.any(
              (side) => isInClosedPeriod(shown.feed, side.occurredOn),
            ))
              const ClosedPeriodNote(),
          ],
          if (transaction.isTransfer &&
              (purpose is ToSavings || isTaken(purpose)))
            WarningBlock(tone: Tone.warn, title: texts.transferDeleteSaved),
          WarningBlock(
            tone: Tone.warn,
            title: otherSide == null
                ? texts.transactionDeleteText
                : texts.transferDeleteBoth,
            text: otherSide == null ? null : texts.transferDeleteApart,
          ),
          if (otherSide != null && shown != null)
            _RuleNote(
              data: data,
              shown: shown,
              currency: currency,
              timeZone: timeZone,
              debit: transaction.minor < 0 ? transaction : otherSide,
              credit: transaction.minor < 0 ? otherSide : transaction,
            ),
        ],
      ),
    );
  }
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
