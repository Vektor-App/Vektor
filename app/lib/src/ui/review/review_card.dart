import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/account.dart';
import '../../local/account_transaction.dart';
import '../app_card.dart';
import '../history/transaction_text.dart';
import '../history/transfer_route.dart';
import '../money_text.dart';
import '../screen_layout.dart';
import '../seen_whole.dart';
import '../theme.dart';
import '../whole_words.dart';

/// What the user can say about a transaction. [keep]: it is a large expense,
/// another income or a transfer between own accounts.
/// [savings]: its money came from a savings pot or from the cushion.
enum ReviewChoice { everyday, keep, savings }

/// `−240.00`, an inflow with a plus.
String signedText(BuildContext context, Money amount) =>
    '${amount.minor > 0 ? '+' : ''}${moneyText(context, amount)}';

/// It waits all the same: the user has corrected its amount or the threshold, or
/// has left it for later. A difference has no threshold to wait for.
bool isBelowThreshold(AccountTransaction transaction, Money threshold) =>
    transaction.kind != TransactionKind.discrepancy &&
    transaction.minor.abs() < threshold.minor;

/// A large transaction or a difference that waits for the user.
class ReviewCard extends StatelessWidget {
  const ReviewCard({
    required this.summary,
    required this.isBusy,
    required this.onChoose,
    required this.onEdit,
    this.onSeparate,
    this.onSpend,
    this.isSavedFor = false,
    this.threshold,
    this.isAgain = false,
    this.running,
    this.refusal,
    super.key,
  });

  final ReviewSummary summary;

  /// Of the user: from which amount an expense or an income is large.
  final Money? threshold;

  /// The user has just undone a decision about it.
  final bool isAgain;

  /// An action of any card is on its way.
  final bool isBusy;

  /// The one of this card that is.
  final ReviewChoice? running;

  /// Why the last choice was not taken.
  final Widget? refusal;
  final ValueChanged<ReviewChoice> onChoose;

  /// Null: it cannot be corrected.
  final VoidCallback? onEdit;

  /// The sides of the transfer are two transactions. Null: it is none, or it
  /// cannot be deleted.
  final VoidCallback? onSeparate;

  /// Says which savings pot it was paid from. Null: it left another account.
  final VoidCallback? onSpend;

  /// The money for it can still be in the savings, on another account.
  final bool isSavedFor;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final transaction = summary.transaction;
    final isExpense = transaction.minor < 0;
    final amount = signedText(
      context,
      Money(transaction.minor, summary.currency),
    );

    return AppCard(
      hasRows: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpace.betweenCards,
        children: [
          for (final child in [
            if (isAgain)
              SeenWhole(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: AppSpace.betweenCards,
                  children: [
                    summary,
                    Semantics(liveRegion: true, child: Text(texts.reviewAgain)),
                  ],
                ),
              )
            else
              summary,
            for (final text in _why(context)) Text(text),
            ?refusal,
            Wrap(
              spacing: AppSpace.inline,
              runSpacing: AppSpace.inline,
              children: [
                for (final (choice, label) in [
                  if (!transaction.isTransfer)
                    (ReviewChoice.everyday, texts.reviewEveryday),
                  (
                    ReviewChoice.keep,
                    transaction.isTransfer
                        ? texts.reviewKeepTransfer
                        : isExpense
                        ? texts.reviewKeepLarge
                        : texts.reviewKeepIncome,
                  ),
                ])
                  SecondaryButton(
                    label: choice == running ? texts.saving : label,
                    semanticsLabel: '$label, $amount',
                    onPressed: isBusy ? null : () => onChoose(choice),
                  ),
                if (onSpend != null)
                  SecondaryButton(
                    label: texts.entryFromPot,
                    semanticsLabel: '${texts.entryFromPot}, $amount',
                    onPressed: isBusy ? null : onSpend,
                  ),
                if (onSeparate != null)
                  SecondaryButton(
                    label: texts.reviewSeparate,
                    semanticsLabel: '${texts.reviewSeparate}, $amount',
                    onPressed: isBusy ? null : onSeparate,
                  ),
              ],
            ),
          ])
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppCard.rowPadding,
              ),
              child: child,
            ),
          // In line with them.
          if (onEdit != null)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton(
                onPressed: isBusy ? null : onEdit,
                child: Text(
                  texts.transactionEdit,
                  semanticsLabel: '${texts.transactionEdit}, $amount',
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// Why it is here, and what a choice changes.
  List<String> _why(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final ReviewSummary(:transaction, :account) = summary;
    final threshold = this.threshold;
    final isExpense = transaction.minor < 0;
    final isDifference = transaction.kind == TransactionKind.discrepancy;

    return [
      if (isDifference)
        isExpense ? texts.reviewBalanceLower : texts.reviewBalanceHigher
      else if (threshold != null)
        isBelowThreshold(transaction, threshold)
            ? texts.reviewBelowThreshold(moneyText(context, threshold))
            : texts.reviewThreshold(moneyText(context, threshold)),
      if (transaction.isTransfer)
        texts.reviewTransfer
      else if (account?.type == AccountType.savings)
        texts.reviewSavingsAccount
      // One in the archive is not in the everyday spending.
      else if (account != null)
        isExpense ? texts.reviewExpenseNow : texts.reviewIncomeNow,
      if (isSavedFor) texts.reviewSavedFor,
      if (isDifference && account != null)
        isExpense ? texts.reviewForgotExpense : texts.reviewForgotIncome,
    ];
  }
}

/// What it was, from which account and when.
class ReviewSummary extends StatelessWidget {
  const ReviewSummary({
    required this.transaction,
    required this.accounts,
    required this.currency,
    required this.now,
    required this.timeZone,
    this.otherSide,
    super.key,
  });

  final AccountTransaction transaction;

  /// Of a transfer.
  final AccountTransaction? otherSide;
  final List<Account> accounts;

  /// Of the account.
  final Currency currency;

  /// On the clocks of [timeZone].
  final DateTime now;
  final String timeZone;

  /// Null: it is in the archive.
  Account? get account => accounts
      .where((account) => account.id == transaction.accountId)
      .firstOrNull;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final ThemeData(:colorScheme, :textTheme) = Theme.of(context);
    final moment = transactionMomentText(context, transaction, now, timeZone);

    return MergeSemantics(
      child: Semantics(
        header: true,
        child: SizedBox(
          width: double.infinity,
          // With a long name or a large font the amount goes to the next line.
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: AppSpace.inline,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (otherSide case final otherSide?)
                    TransferRoute(
                      route: routeOf(texts, accounts, transaction, otherSide),
                      style: textTheme.titleMedium!,
                    )
                  else
                    WholeWords(
                      transactionName(texts, transaction),
                      style: textTheme.titleMedium!,
                    ),
                  Text(
                    otherSide == null
                        ? '${account?.name ?? texts.transactionNoAccount} · '
                              '$moment'
                        : moment,
                    style: textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  signedText(context, Money(transaction.minor, currency)),
                  style: textTheme.titleLarge,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
