import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/time_zone.dart';
import '../day_text.dart';
import '../money_text.dart';

/// Older than this, a balance says so (design §8, "Staleness").
const _oldAfter = Duration(days: 3);

/// `notification, today 14:20`, and under it the holds and the posted balance.
/// [now] is on the clocks of [timeZone].
String balanceText(
  BuildContext context,
  BalanceView balance,
  DateTime now,
  String timeZone,
) {
  final texts = AppLocalizations.of(context);
  final BalanceView(:source, :holds, :posted) = balance;
  final asOf = inTimeZone(balance.asOf, timeZone);
  final (name, time) = switch (source) {
    BalanceSource.notification => (
      texts.balanceNotification,
      momentText(context, asOf, now),
    ),
    // It has only a day.
    BalanceSource.statement => (
      texts.balanceStatement,
      dayText(context, dayOf(asOf), today: dayOf(now)),
    ),
    BalanceSource.manual => (
      texts.balanceManual,
      momentText(context, asOf, now),
    ),
  };

  return [
    '$name, $time',
    if (holds.minor != 0)
      texts.balanceHold(moneyText(context, Money(0, holds.currency) - holds)),
    if (posted != null) texts.balancePosted(moneyText(context, posted)),
  ].join('\n');
}

/// `updated 5 days ago`, null while the balance is not old.
String? oldBalanceText(
  BuildContext context,
  BalanceView balance,
  DateTime now,
  String timeZone,
) => now.difference(balance.asOf) > _oldAfter
    ? AppLocalizations.of(context).balanceOld(
        dayOf(inTimeZone(balance.asOf, timeZone)).daysUntil(dayOf(now)),
      )
    : null;
