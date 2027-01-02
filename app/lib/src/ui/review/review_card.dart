import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/account.dart';
import '../../local/account_transaction.dart';
import '../../local/time_zone.dart';
import '../app_card.dart';
import '../card_columns.dart';
import '../day_text.dart';
import '../history/transaction_text.dart';
import '../history/transfer_route.dart';
import '../money_text.dart';
import '../screen_layout.dart';
import '../seen_whole.dart';
import '../theme.dart';
import '../whole_words.dart';

/// Something that the user can say about a transaction, or do with it.
typedef ReviewAction = ({String label, VoidCallback onPressed, bool isRunning});

/// `−240.00`, an inflow with a plus. With [showsCode] the code of the currency is
/// after it.
String signedText(
  BuildContext context,
  Money amount, {
  bool showsCode = false,
}) {
  final text = showsCode
      ? moneyCodeText(context, amount)
      : moneyText(context, amount);

  return '${amount.minor > 0 ? '+' : ''}$text';
}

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
    required this.actions,
    required this.onEdit,
    this.isSavedFor = false,
    this.sorted,
    this.late,
    this.onOpenLate,
    this.threshold,
    this.isAgain = false,
    this.undone,
    this.refusal,
    super.key,
  });

  final ReviewSummary summary;

  /// Of the user: from which amount an expense or an income is large.
  final Money? threshold;

  /// The user has just undone a decision about it.
  final bool isAgain;

  /// Why it is here again, when another person has done that.
  final String? undone;

  /// An action of any card is on its way.
  final bool isBusy;
  final List<ReviewAction> actions;

  /// Why the last choice was not taken.
  final Widget? refusal;

  /// Null: it cannot be corrected.
  final VoidCallback? onEdit;

  /// Of the same balance, with the other sign: it was decided before, and this one
  /// is what does not fit it.
  final AccountTransaction? sorted;

  /// The only one that has come after [sorted] and before its balance.
  final AccountTransaction? late;

  /// Opens [late], or the history of the account when it is null. Null: the
  /// account is not among those of the user.
  final VoidCallback? onOpenLate;

  /// The money for it can still be in the savings, on another account.
  final bool isSavedFor;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final amount = signedText(
      context,
      Money(summary.transaction.minor, summary.currency),
      showsCode: !(summary.account?.isPrimary ?? true),
    );

    return AppCard(
      hasRows: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpace.betweenCards,
        children: [
          _inset(
            isAgain
                ? SeenWhole(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: AppSpace.betweenCards,
                      children: [
                        summary,
                        Semantics(
                          liveRegion: true,
                          child: Text(texts.reviewAgain),
                        ),
                      ],
                    ),
                  )
                : summary,
          ),
          if (sorted case final sorted?)
            _inset(AtMost.of(Text(_whyLate(context, sorted)))),
          // In line with the text.
          if (onOpenLate case final onOpenLate?)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton(
                onPressed: onOpenLate,
                child: Text(switch (late?.minor) {
                  null => texts.reviewLateHistoryOpen,
                  < 0 => texts.reviewLateExpenseOpen,
                  _ => texts.reviewLateIncomeOpen,
                }),
              ),
            ),
          for (final text in _why(context)) _inset(AtMost.of(Text(text))),
          if (refusal case final refusal?) _inset(refusal),
          _inset(
            Wrap(
              spacing: AppSpace.inline,
              runSpacing: AppSpace.inline,
              children: [
                for (final (:label, :onPressed, :isRunning) in actions)
                  SecondaryButton(
                    label: isRunning ? texts.saving : label,
                    semanticsLabel: '$label, $amount',
                    onPressed: isBusy ? null : onPressed,
                  ),
              ],
            ),
          ),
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

  Widget _inset(Widget child) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: AppCard.rowPadding),
    child: child,
  );

  String _whyLate(BuildContext context, AccountTransaction sorted) {
    final texts = AppLocalizations.of(context);
    String sizeOf(AccountTransaction transaction) =>
        moneyText(context, Money(transaction.minor.abs(), summary.currency));
    final amount = sizeOf(sorted);
    final isExpense = sorted.minor < 0;
    final late = this.late;

    if (late == null) {
      return isExpense
          ? texts.reviewLateExpense(amount)
          : texts.reviewLateIncome(amount);
    }

    final day = dayText(context, late.occurredOn, today: dayOf(summary.now));
    final (one, delete, bank) = isExpense
        ? (
            texts.reviewLateExpenseOne(amount, sizeOf(late), day),
            texts.reviewLateExpenseDelete(amount),
            texts.reviewLateExpenseBank,
          )
        : (
            texts.reviewLateIncomeOne(amount, sizeOf(late), day),
            texts.reviewLateIncomeDelete(amount),
            texts.reviewLateIncomeBank,
          );

    // What the bank has sent is real.
    final isEntered = late.sources.every(
      (source) => source == BalanceSource.manual,
    );

    return '$one ${isEntered ? delete : bank}';
  }

  /// Why it is here, and what a choice changes.
  List<String> _why(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final ReviewSummary(:transaction, account: own) = summary;
    final account = own == null || own.isArchived ? null : own;
    final threshold = this.threshold;
    final isExpense = transaction.minor < 0;
    final isDifference = transaction.kind == TransactionKind.discrepancy;

    return [
      ?undone,
      if (isDifference) ...[
        if (sorted == null)
          isExpense ? texts.reviewBalanceLower : texts.reviewBalanceHigher,
      ] else if (threshold != null)
        isBelowThreshold(transaction, threshold)
            ? texts.reviewBelowThreshold(moneyText(context, threshold))
            : texts.reviewThreshold(moneyText(context, threshold)),
      if (transaction.isTransfer)
        texts.reviewTransfer
      else if (account?.type == AccountType.savings)
        texts.reviewSavingsAccount
      // One in the archive is not in the everyday spending, and the second
      // currency never is.
      else if (account != null && account.isPrimary)
        isExpense ? texts.reviewExpenseNow : texts.reviewIncomeNow,
      if (isSavedFor) texts.reviewSavedFor,
      if (isDifference && account != null && sorted == null)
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

  Account? get account => accounts
      .where((account) => account.id == transaction.accountId)
      .firstOrNull;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final ThemeData(:colorScheme, :textTheme) = Theme.of(context);
    final account = this.account;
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
                        ? '${accountNameIn(texts, account, currency)} · $moment'
                        : account?.isPrimary ?? true
                        ? moment
                        : currencyLabel(moment, currency),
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
