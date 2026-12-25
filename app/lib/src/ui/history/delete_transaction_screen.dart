import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/account_transaction.dart';
import '../../local/user_data.dart';
import '../command_form.dart';
import '../entry/closed_period.dart';
import '../feed/feed_builder.dart';
import '../screen_layout.dart';
import '../seen_whole.dart';
import '../tone.dart';
import '../warning_block.dart';
import '../plan/plan_item_name.dart';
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
          title: transaction.isTransfer
              ? texts.transferDeleteTitle
              : texts.transactionDeleteTitle,
        ),
        // Another device has joined it, and this one does not know it yet.
        fieldErrors: {'otherSideId': texts.transferChanged},
        finalRefusal: (error) => error.code == DomainErrorCode.savingsUsed
            ? _SavingsUsed(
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
              (purpose is ToSavings ||
                  purpose is FromGoal ||
                  purpose is FromCushion))
            WarningBlock(tone: Tone.warn, title: texts.transferDeleteSaved),
          WarningBlock(
            tone: Tone.warn,
            title: otherSide == null
                ? texts.transactionDeleteText
                : texts.transferDeleteBoth,
            text: otherSide == null ? null : texts.transferDeleteApart,
          ),
        ],
      ),
    );
  }
}

/// The goals or the cushion that do not have the money of a transfer any more.
class _SavingsUsed extends StatelessWidget {
  const _SavingsUsed({
    required this.data,
    required this.ids,
    required this.savings,
  });

  final UserData data;

  /// Of the plan items, as the server has sent them.
  final Object? ids;

  /// The goals and the cushion of the plan. Null when there is no feed.
  final List<SavingsView>? savings;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final _SavingsUsed(:ids, :savings) = this;

    return StreamBuilder(
      stream: data.planItems,
      builder: (_, items) {
        final spent = <String>[];
        final gone = <String>[];

        if (ids is List && savings != null) {
          for (final item in items.data ?? const <PlanItem>[]) {
            if (!ids.contains(item.id)) continue;

            final isInPlan = savings.any((view) => view.itemId == item.id);
            if (planItemName(texts, item) case final name?) {
              (isInPlan ? spent : gone).add(name);
            }
          }
        }

        final reasons = [
          if (spent.isNotEmpty) texts.savingsUsedSpent(spent.join(', ')),
          if (gone.isNotEmpty) texts.savingsUsedGone(gone.join(', ')),
        ];

        return Semantics(
          liveRegion: true,
          child: WarningBlock(
            tone: Tone.bad,
            title: texts.savingsUsed,
            // Null while this device does not have the items yet.
            text: reasons.isEmpty ? null : reasons.join('\n'),
          ),
        );
      },
    );
  }
}
