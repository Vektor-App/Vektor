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
Money? lastBalanceOf(Account account, FeedView? feed) => feed
    ?.current
    .archivedBalances
    .where((balance) => balance.accountId == account.id)
    .firstOrNull
    ?.available;

/// What [change] of the balances does. Null when nothing.
String? canSpendEffect(BuildContext context, Account account, Money change) {
  if (account.type != AccountType.everyday || change.minor == 0) return null;

  final texts = AppLocalizations.of(context);
  final amount = moneyText(context, Money(change.minor.abs(), change.currency));

  return change.isNegative
      ? texts.canSpendLower(amount)
      : texts.canSpendHigher(amount);
}
