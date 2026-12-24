import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/account_transaction.dart';
import '../../local/user_data.dart';
import '../app_card.dart';
import '../feed/feed_builder.dart';
import '../screen_layout.dart';

/// Gives the transactions of all accounts and the feed to [builder].
class HistoryBuilder extends StatelessWidget {
  const HistoryBuilder({
    required this.data,
    required this.timeZone,
    required this.title,
    required this.builder,
    super.key,
  });

  final UserData data;

  /// Of the user.
  final String timeZone;

  /// Of the screen, until they are read.
  final String title;
  final Widget Function(
    BuildContext context,
    FeedData shown,
    List<AccountTransaction> transactions,
  )
  builder;

  @override
  Widget build(BuildContext context) => StreamBuilder(
    stream: data.transactions,
    builder: (_, transactions) => FeedDataBuilder(
      data: data,
      timeZone: timeZone,
      builder: (context, shown) {
        final list = transactions.data;
        if (shown != null && list != null) return builder(context, shown, list);

        return ScreenLayout(
          header: BackHeader(title: title),
          children: [
            AppCard(child: Text(AppLocalizations.of(context).devicesLoading)),
          ],
        );
      },
    ),
  );
}
