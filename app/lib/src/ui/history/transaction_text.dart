import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/account_transaction.dart';
import '../../local/time_zone.dart';
import '../day_text.dart';
import '../entry/moment_field.dart';

/// Where it was, else what it is.
String transactionName(
  AppLocalizations texts,
  AccountTransaction transaction,
) =>
    transaction.merchant ??
    switch (transaction) {
      AccountTransaction(kind: TransactionKind.discrepancy) =>
        texts.transactionUnknown,
      AccountTransaction(minor: < 0) => texts.entryExpense,
      _ => texts.entryIncome,
    };

/// What the user has said about it. Null while that waits, and for what this
/// version does not know.
String? transactionKindText(
  AppLocalizations texts,
  AccountTransaction transaction,
) => switch (transaction.assignment) {
  LargeOther() => texts.transactionOther,
  OtherIncome() => texts.transactionOtherIncome,
  Everyday() => texts.transactionEveryday,
  OwnTransfer() => texts.transactionTransfer,
  // What it was for is in the transfer.
  null when transaction.isTransfer => texts.transactionTransfer,
  null when transaction.kind == TransactionKind.everyday =>
    texts.transactionEveryday,
  _ => null,
};

/// One in the history of [transaction], null while it was not said.
String purposeText(
  AppLocalizations texts,
  AccountTransaction transaction,
  Assignment? assignment,
) => switch (assignment) {
  Everyday() => texts.transactionEveryday,
  LargeOther() => texts.transactionOther,
  OtherIncome() => texts.transactionOtherIncome,
  PaymentPaid() => texts.paymentKind.toLowerCase(),
  OwnTransfer() => texts.transactionTransfer,
  null when transaction.kind == TransactionKind.everyday =>
    texts.transactionEveryday,
  null => texts.transactionToReview,
  _ => texts.transactionOtherPurpose,
};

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
