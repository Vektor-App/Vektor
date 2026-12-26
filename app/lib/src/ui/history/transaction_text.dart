import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/account.dart';
import '../../local/account_transaction.dart';
import '../../local/time_zone.dart';
import '../../local/transfer.dart';
import '../day_text.dart';
import '../entry/moment_field.dart';

/// Where it was, else what it is. [otherAccount] is of the other side of a
/// transfer, [purpose] of the transfer that the [transaction] is a side of.
String transactionName(
  AppLocalizations texts,
  AccountTransaction transaction, {
  String? otherAccount,
  Assignment? purpose,
}) =>
    transaction.merchant ??
    switch (transaction) {
      AccountTransaction(kind: TransactionKind.discrepancy) =>
        texts.transactionUnknown,
      AccountTransaction(isTransfer: true) => switch (otherAccount) {
        // It can be a purchase as well.
        null when transaction.minor < 0 && isTaken(purpose) =>
          texts.entryExpense,
        null when purpose is ToSavings && purpose.isFromOutside =>
          texts.originOutside,
        // The user has not said that it is a transfer.
        null when transaction.minor > 0 && _isUnsaid(purpose) =>
          texts.splitAside,
        null => texts.transferName,
        final name when transaction.minor < 0 => texts.transferTo(name),
        final name => texts.transferFrom(name),
      },
      AccountTransaction(minor: < 0) => texts.entryExpense,
      _ => texts.entryIncome,
    };

/// The account of the other side of a transfer. Null when it is not known.
String? otherAccountName(
  AccountTransaction transaction,
  List<AccountTransaction> all,
  List<Account> accounts,
) {
  final id = transaction.otherSideIn(all)?.accountId;

  return accounts.where((account) => account.id == id).firstOrNull?.name;
}

/// The names of the accounts of a transfer with both sides.
({String from, String to}) routeOf(
  AppLocalizations texts,
  List<Account> accounts,
  AccountTransaction side,
  AccountTransaction otherSide,
) {
  String nameOf(AccountTransaction side) =>
      accounts
          .where((account) => account.id == side.accountId)
          .firstOrNull
          ?.name ??
      texts.transactionNoAccount;

  return side.minor < 0
      ? (from: nameOf(side), to: nameOf(otherSide))
      : (from: nameOf(otherSide), to: nameOf(side));
}

/// What the user has said about it. Null while that waits, and for what this
/// version does not know. [purpose] is that of its transfer, [isAlone]: its
/// other side is not known.
String? transactionKindText(
  AppLocalizations texts,
  AccountTransaction transaction, {
  Assignment? purpose,
  bool isAlone = false,
}) => switch (purpose ?? transaction.assignment) {
  PeopleUnexpected() => texts.transactionPeople,
  EventSpend() => texts.eventKind.toLowerCase(),
  PaymentPaid() => texts.paymentKind.toLowerCase(),
  Payout() => texts.transactionPayout,
  LargeOther() => texts.transactionOther,
  OtherIncome() => texts.transactionOtherIncome,
  Everyday() => texts.transactionEveryday,
  FromGoal() => texts.transactionFromPot,
  FromCushion() => texts.transactionFromCushion,
  ToSavings(isFromOutside: true) => texts.transactionOutside,
  final assignment
      when isAlone && transaction.minor > 0 && _isUnsaid(assignment) =>
    texts.transactionToSavings,
  OwnTransfer() || ToSavings() => texts.transactionTransfer,
  // What it was for is in the transfer.
  null when transaction.isTransfer => texts.transactionTransfer,
  null when transaction.kind == TransactionKind.everyday =>
    texts.transactionEveryday,
  _ => null,
};

/// Set aside, but not where the money is from.
bool _isUnsaid(Assignment? purpose) =>
    purpose is ToSavings && purpose.from == null;

/// One in the history of [transaction], null while it was not said.
String purposeText(
  AppLocalizations texts,
  AccountTransaction transaction,
  Assignment? assignment,
) => switch (assignment) {
  Everyday() => texts.transactionEveryday,
  PeopleUnexpected() => texts.transactionPeople,
  EventSpend() => texts.eventKind.toLowerCase(),
  Payout() => texts.transactionPayout,
  LargeOther() => texts.transactionOther,
  OtherIncome() => texts.transactionOtherIncome,
  PaymentPaid() => texts.paymentKind.toLowerCase(),
  OwnTransfer() => texts.transactionTransfer,
  ToSavings(:final from) => switch (from) {
    null => texts.transactionToSavings,
    MoneyOrigin.own => texts.transactionToSavingsOwn,
    MoneyOrigin.outside => texts.transactionToSavingsOutside,
  },
  FromGoal() => texts.transactionFromPot,
  FromCushion() => texts.transactionFromCushion,
  null when transaction.kind == TransactionKind.everyday =>
    texts.transactionEveryday,
  null => texts.transactionToReview,
  _ => texts.transactionOtherPurpose,
};

String sourceText(AppLocalizations texts, BalanceSource source) =>
    switch (source) {
      BalanceSource.notification => texts.balanceNotification,
      BalanceSource.statement => texts.balanceStatement,
      BalanceSource.manual => texts.balanceManual,
    };

/// `by hand and notification`.
String sourcesText(AppLocalizations texts, Set<BalanceSource> sources) {
  final [...first, last] = [
    for (final source in sources) sourceText(texts, source),
  ];

  return first.isEmpty ? last : texts.joinedSources(first.join(', '), last);
}

/// Why a transaction cannot be edited or deleted.
String transactionLockText(
  AppLocalizations texts,
  AccountTransaction transaction,
) => switch (transaction) {
  AccountTransaction(kind: TransactionKind.discrepancy) =>
    texts.transactionLockedUnknown,
  AccountTransaction(isHold: true) => texts.transactionLockedHold,
  AccountTransaction(source: != BalanceSource.manual) =>
    texts.transactionLockedText,
  AccountTransaction(isTransfer: true) ||
  AccountTransaction(
    assignment: OwnTransfer(),
  ) => texts.transactionLockedTransfer,
  AccountTransaction(isMerged: true) => texts.transactionLockedMerged,
  AccountTransaction(assignment: Payout()) => texts.transactionLockedPayout,
  AccountTransaction(assignment: PaymentPaid()) =>
    texts.transactionLockedPayment,
  _ => texts.transactionLockedOther,
};

/// `14:20`, null for a line of a statement.
String? transactionTimeText(
  BuildContext context,
  AccountTransaction transaction,
  String timeZone,
) {
  final at = transaction.occurredAt;
  if (at == null) return null;

  return DateFormat.Hm(Localizations.localeOf(context).toLanguageTag())
      .format(inTimeZone(at, timeZone));
}

/// `Mar 2, 17:40`. [now] is on the clocks of [timeZone].
String transactionMomentText(
  BuildContext context,
  AccountTransaction transaction,
  DateTime now,
  String timeZone,
) => switch (transaction.occurredAt) {
  null => dayText(context, transaction.occurredOn, today: dayOf(now)),
  final at => dayAndTimeText(
    AppLocalizations.of(context),
    inTimeZone(at, timeZone),
    now,
  ),
};
