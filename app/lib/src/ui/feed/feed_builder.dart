import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';
import 'package:vektor_sync/vektor_sync.dart';

import '../../local/account.dart';
import '../../local/time_zone.dart';
import '../../local/user_data.dart';
import 'balance_text.dart';

/// What the feed and its breakdown are drawn from.
typedef FeedData = ({
  List<Account> accounts,

  /// With the archived ones: for the names.
  List<Account> allAccounts,

  /// Null: there are no numbers to show, [isUnreadable] tells why.
  FeedView? feed,

  /// The feed is of a newer version than the app. Else the server could not
  /// compute it.
  bool isUnreadable,

  /// The server does not have every record of this device yet.
  bool hasUnsent,

  /// The day of the oldest everyday balance, only when it is too old. Without a
  /// connection a balance gets old too, so it is not taken from the server.
  LocalDate? balanceAsOf,

  /// On the clocks of the user.
  DateTime now,

  /// The moment of the last sync while there is no connection, else null.
  DateTime? offlineSince,
});

extension FeedAccounts on FeedData {
  /// The [accounts] that the plan and the savings can use: those in the primary
  /// currency.
  List<Account> get planAccounts => [
    for (final account in accounts)
      if (account.isPrimary) account,
  ];
}

/// Gives them to [builder], null until they are read. Every answer of the server
/// and every try to reach it draws again, so "today" does not stay behind.
class FeedDataBuilder extends StatelessWidget {
  const FeedDataBuilder({
    required this.data,
    required this.timeZone,
    required this.builder,
    super.key,
  });

  final UserData data;

  /// Of the user.
  final String timeZone;
  final Widget Function(BuildContext context, FeedData? shown) builder;

  @override
  Widget build(BuildContext context) => StreamBuilder<SyncStatus>(
    stream: data.engine.status,
    builder: (_, status) => StreamBuilder(
      stream: data.allAccounts,
      builder: (_, accounts) => StreamBuilder(
        stream: data.feed,
        builder: (context, feed) {
          final all = accounts.data;
          final saved = feed.data;
          if (all == null || saved == null) return builder(context, null);

          final list = [
            for (final account in all)
              if (!account.isArchived) account,
          ];
          final now = inTimeZone(data.now(), timeZone);
          final asOf = status.data?.dataAsOf;

          return builder(context, (
            accounts: list,
            allAccounts: all,
            feed: saved.view,
            isUnreadable: saved.isUnreadable,
            hasUnsent: saved.hasUnsent,
            balanceAsOf: _oldBalance(list, saved.view, now),
            now: now,
            offlineSince: (status.data?.online ?? true) || asOf == null
                ? null
                : inTimeZone(asOf, timeZone),
          ));
        },
      ),
    ),
  );

  LocalDate? _oldBalance(List<Account> accounts, FeedView? feed, DateTime now) {
    final everyday = {
      for (final account in accounts)
        if (account.isPrimary && account.type == AccountType.everyday)
          account.id,
    };
    final old = [
      for (final balance in feed?.current.balances ?? const <BalanceView>[])
        if (everyday.contains(balance.accountId) && isOldBalance(balance, now))
          balance.asOf,
    ]..sort();

    return old.isEmpty ? null : dayOf(inTimeZone(old.first, timeZone));
  }
}
