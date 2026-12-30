import 'package:flutter/widgets.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/account.dart';
import '../../local/time_zone.dart';
import '../day_text.dart';
import '../money_text.dart';

/// `Archived on Jan 20`. [now] is on the clocks of [timeZone].
String archivedOn(
  BuildContext context,
  DateTime? at,
  DateTime now,
  String timeZone,
) {
  final texts = AppLocalizations.of(context);

  return at == null
      ? texts.archivedAlready
      : texts.archivedOn(
          dayText(context, dayOf(inTimeZone(at, timeZone)), today: dayOf(now)),
        );
}

/// What was on the archived [account]: it counts again when the account is back.
/// Null when it is not known, also from a server of an older version.
BalanceView? lastBalanceOf(Account account, FeedView? feed) => feed
    ?.current
    .archivedBalances
    .where((balance) => balance.accountId == account.id)
    .firstOrNull;

/// What restoring [account] changes, as lines. None when nothing does, or when
/// [balance] is not known.
List<String> restoreEffect(
  BuildContext context,
  Account account,
  BalanceView? balance,
) {
  if (balance == null) return const [];

  final texts = AppLocalizations.of(context);
  final BalanceView(:available, :besides) = balance;
  final effect = canSpendEffect(context, account, available, besides);

  return [
    if (effect != null || besides != null)
      texts.accountRestoreEffect(effect ?? texts.canSpendSame),
    if (besides != null) texts.accountRestoreBesides,
  ];
}

/// What becomes of "can spend" when the balance of [account] changes by
/// [amount], and by [besides], see `BalanceView`. Null when nothing.
String? canSpendEffect(
  BuildContext context,
  Account account,
  Money amount,
  Money? besides,
) {
  // The plan is in the primary currency.
  if (!account.isPrimary) return null;

  final change =
      (account.type == AccountType.everyday
          ? amount
          : Money(0, amount.currency)) +
      (besides ?? Money(0, amount.currency));
  if (change.minor == 0) return null;

  final texts = AppLocalizations.of(context);
  final text = moneyText(context, Money(change.minor.abs(), change.currency));

  return change.isNegative
      ? texts.canSpendLower(text)
      : texts.canSpendHigher(text);
}
