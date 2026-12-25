import 'package:flutter/widgets.dart';

import '../../local/account_transaction.dart';
import '../../local/review_item.dart';
import '../../local/user_data.dart';

/// What waits for the user, see [waitingOf], with all transactions.
typedef ReviewData = ({
  Map<String, String> waiting,
  List<AccountTransaction> transactions,
});

/// Gives it to [builder], null until it is read.
class ReviewBuilder extends StatelessWidget {
  const ReviewBuilder({required this.data, required this.builder, super.key});

  final UserData data;
  final Widget Function(BuildContext context, ReviewData? review) builder;

  @override
  Widget build(BuildContext context) => StreamBuilder(
    stream: data.reviewItems,
    builder: (_, items) => StreamBuilder(
      stream: data.transactions,
      builder: (context, transactions) {
        final list = transactions.data;

        return builder(
          context,
          items.data == null || list == null
              ? null
              : (waiting: waitingOf(items.data!, list), transactions: list),
        );
      },
    ),
  );
}
