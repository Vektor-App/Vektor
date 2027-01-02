import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/account_transaction.dart';
import '../../local/pair.dart';
import '../../local/shared_record.dart';
import '../card_columns.dart';
import '../day_text.dart';
import '../debts/debt_text.dart';
import '../money_text.dart';
import '../pairs/pair_text.dart';
import 'ledger_builder.dart';

/// `Sam paid`, or who gave the money. The other one is [name].
String payerText(
  AppLocalizations texts,
  String name,
  Payer payer, {
  required bool isSettlement,
}) => switch ((isSettlement, payer)) {
  (false, Payer.me) => texts.ledgerYouPaid,
  (false, Payer.partner) => texts.ledgerTheyPaid(name),
  (true, Payer.me) => texts.ledgerYouGave(name),
  (true, Payer.partner) => texts.ledgerTheyGave(name),
};

/// `Sam paid 36.00`.
String recordText(
  BuildContext context,
  String name,
  SharedRecord record,
  Currency currency,
) {
  final texts = AppLocalizations.of(context);

  return texts.debtNamedAmount(
    payerText(texts, name, record.payer, isSettlement: record.isSettlement),
    moneyText(context, Money(record.minor, currency)),
  );
}

/// What was paid for, else what kind of a record it is.
String recordName(AppLocalizations texts, SharedRecord record) =>
    record.whatFor ??
    (record.isSettlement ? texts.ledgerSettlement : texts.ledgerExpense);

/// `Shared expense: Sam`, for a transaction.
String linkedRecordText(AppLocalizations texts, LinkedRecord linked) =>
    texts.debtLinked(
      linked.record.isSettlement ? texts.ledgerSettlement : texts.ledgerExpense,
      partnerText(texts, linked.pair),
    );

/// `From an account in another currency`, or to one.
String otherAccountText(AppLocalizations texts, Payer payer) =>
    payer == Payer.me
    ? texts.ledgerFromOtherAccount
    : texts.ledgerToOtherAccount;

/// What that means for the user in a ledger in [currency], and what is left to
/// do. The second one is not a part of the everyday spending.
String otherAccountNote(
  AppLocalizations texts,
  Payer payer,
  Currency currency, {
  required bool isSecond,
}) => [
  switch ((isSecond, payer)) {
    (true, Payer.me) => texts.ledgerOtherRecordPayment,
    (true, Payer.partner) => texts.ledgerOtherRecordMoney,
    (false, Payer.me) => texts.ledgerOtherNotLeft(currency.code),
    (false, Payer.partner) => texts.ledgerOtherNotCome(currency.code),
  },
  texts.ledgerOnlyYou,
].join('\n');

/// `With sam`. Of a deleted account only that.
String ledgerWithText(AppLocalizations texts, Pair pair) =>
    switch (pair.partner) {
      null => texts.pairsDeletedAccount,
      final name => texts.ledgerWith(name),
    };

/// Why the ledger of the broken [pair] can only be read.
String brokenText(AppLocalizations texts, Pair? pair) =>
    pair != null && pair.partner == null
    ? texts.ledgerAccountDeletedText
    : texts.ledgerBrokenText;

/// Why it cannot be said that a transaction of the broken [pair] was something
/// else.
String brokenPurposeText(AppLocalizations texts, Pair pair) =>
    switch (pair.partner) {
      null => texts.ledgerDeletedPurpose,
      final name => texts.ledgerBrokenPurpose(name),
    };

/// Why nobody has said any more what the [transaction] was. Null: the other one
/// has nothing to do with it.
String? undoneText(
  AppLocalizations texts,
  LedgerData ledger,
  AccountTransaction transaction,
) => switch (ledger.undoneBy(transaction)) {
  null => null,
  (:final pair, :final change) =>
    (change.became.isDeleted ?? false
        ? texts.ledgerUndoneDeleted
        : texts.ledgerUndonePayer)(partnerText(texts, pair)),
};

/// `shared equally`, or what the user has of it.
String sharesText(BuildContext context, ShareSpec shares) {
  final texts = AppLocalizations.of(context);

  return switch (shares) {
    EqualShares() => texts.ledgerSharedEqually,
    PercentShares(:final own) => texts.ledgerSharedOwn('$own%'),
    AmountShares(:final own) => texts.ledgerSharedOwn(moneyText(context, own)),
  };
}

/// `Sam owes you 64.00`, `Settled` when nobody owes anything. [showsCode]: see
/// `LedgerData.showsCode`.
String ledgerBalanceText(
  BuildContext context,
  String name,
  Money balance, {
  bool showsCode = false,
}) {
  final texts = AppLocalizations.of(context);
  final amount = Money(balance.minor.abs(), balance.currency);

  return balance.minor == 0
      ? texts.debtSettled
      : texts.debtNamedAmount(
          balance.isNegative
              ? texts.debtNamedByMe(name)
              : texts.debtNamedToMe(name),
          showsCode
              ? moneyCodeText(context, amount)
              : moneyText(context, amount),
        );
}

/// `+50.00`, what a record has made of the balance.
String claimText(BuildContext context, Money claim) =>
    '${claim.minor > 0 ? '+' : ''}${moneyText(context, claim)}';

/// What a record makes of the balance with [name]. A settlement that turns the
/// debt around may be a mistake, an expense does so every day.
class LedgerChange extends StatelessWidget {
  const LedgerChange({
    required this.name,
    required this.was,
    required this.becomes,
    this.isSettlement = false,
    super.key,
  });

  final String name;
  final Money was;
  final Money becomes;
  final bool isSettlement;

  @override
  Widget build(BuildContext context) {
    if (isSettlement || !DebtChange.turns(was, becomes)) {
      return DebtChange(name: name, was: was, becomes: becomes);
    }

    final texts = AppLocalizations.of(context);
    final amount = debtMoneyText(context, becomes);

    return Text(
      becomes.isNegative
          ? texts.debtOppositeByMe(name, amount)
          : texts.debtOppositeToMe(name, amount),
      style: Theme.of(context).textTheme.bodyLarge,
    );
  }
}

/// Whose [linked] record a transaction is, and what becomes of it when the
/// transaction gets the [amount] or the [day]. Null: it keeps it. Zero: it is not
/// of the record any more.
class LinkedRecordChange extends StatelessWidget {
  const LinkedRecordChange({
    required this.linked,
    required this.currency,
    required this.today,
    this.amount,
    this.day,
    super.key,
  });

  final LinkedRecord linked;

  /// Of the ledger.
  final Currency currency;
  final LocalDate today;

  /// Without the sign.
  final Money? amount;
  final LocalDate? day;

  /// The part of the other one when it does not fit in [amount] any more:
  /// parts in amounts stay, and only that of the payer changes. Null: it fits.
  static Money? above(LinkedRecord linked, Money? amount) {
    if (amount == null) return null;

    final record = linked.record;
    final other = record.shares is! AmountShares
        ? null
        : claimOfRecord(record, amount.currency);

    return linked.follows != true || amount.minor == 0 || other == null
        ? null
        : other.minor.abs() > amount.minor
        ? Money(other.minor.abs(), other.currency)
        : null;
  }

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final (:pair, :record, :follows, :balance) = linked;
    final name = partnerText(texts, pair);
    final was = Money(record.minor, currency);
    final amount = this.amount ?? was;
    final day = this.day == record.date ? null : this.day;
    final isGone = amount.minor == 0;
    final claim = claimOfRecord(record, currency);
    // Parts in amounts: that of the payer changes.
    final next = isGone
        ? Money(0, currency)
        : record.shares is AmountShares
        ? claim
        : claimOf(amount, record.payer, record.shares)!;
    final other = above(linked, this.amount);
    final dayName = day == null ? null : dayText(context, day, today: today);

    return CardGroup(
      children: [
        Text(
          texts.debtLinkedAmount(
            linkedRecordText(texts, linked),
            moneyText(context, was),
          ),
        ),
        if (follows != true)
          Text(
            follows == null ? texts.ledgerMayFollow : texts.ledgerEffectStays,
          )
        else if (other != null)
          Text(
            texts.ledgerEffectBelow(name, moneyText(context, other)),
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          )
        else ...[
          if (isGone)
            Text(texts.ledgerEffectGone)
          else if (amount != was)
            Text(
              dayName == null
                  ? texts.ledgerEffectAmount(moneyText(context, amount), name)
                  : texts.ledgerEffectAmountDay(
                      moneyText(context, amount),
                      dayName,
                      name,
                    ),
            )
          else if (dayName != null)
            Text(texts.ledgerEffectDay(dayName, name)),
          if (balance != null && next != claim)
            LedgerChange(
              name: name,
              was: balance,
              becomes: balance + next - claim,
              isSettlement: record.isSettlement,
            ),
        ],
      ],
    );
  }
}
