import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';
import 'package:vektor_sync/vektor_sync.dart';

import '../../local/account.dart';
import '../../local/time_zone.dart';
import '../../local/user_data.dart';

/// What the feed and its breakdown are drawn from.
typedef FeedData = ({
  List<Account> accounts,

  /// Null: the server could not compute it.
  FeedView? feed,

  /// On the clocks of the user.
  DateTime now,

  /// The moment of the last sync while there is no connection, else null.
  DateTime? offlineSince,
});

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
      stream: data.accounts,
      builder: (_, accounts) => StreamBuilder(
        stream: data.feed,
        builder: (context, feed) {
          final list = accounts.data;
          // No feed is an answer too.
          final isRead = feed.connectionState != ConnectionState.waiting;
          final asOf = status.data?.dataAsOf;

          return builder(
            context,
            list == null || !isRead
                ? null
                : (
                    accounts: list,
                    feed: feed.data,
                    now: inTimeZone(data.now(), timeZone),
                    offlineSince: (status.data?.online ?? true) || asOf == null
                        ? null
                        : inTimeZone(asOf, timeZone),
                  ),
          );
        },
      ),
    ),
  );
}
