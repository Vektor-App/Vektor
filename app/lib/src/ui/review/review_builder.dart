import 'package:flutter/widgets.dart';

import '../../local/account_transaction.dart';
import '../../local/review_item.dart';
import '../../local/user_data.dart';

/// What waits for the user, see [waitingOf], with all transactions and with all
/// notifications that were not recognized.
typedef ReviewData = ({
  Map<String, String> waiting,
  List<AccountTransaction> transactions,
  Set<String> waitingUnrecognized,
  List<UnrecognizedItem> unrecognized,
});

int waitingCount(ReviewData review) =>
    review.waiting.length + review.waitingUnrecognized.length;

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
      builder: (_, transactions) => StreamBuilder(
        stream: data.unrecognized,
        builder: (_, unrecognized) => StreamBuilder(
          stream: data.replaced,
          builder: (context, replaced) {
            final list = transactions.data;
            final caught = unrecognized.data;

            return builder(
              context,
              items.data == null || list == null || caught == null
                  ? null
                  : (
                      waiting: waitingOf(items.data!, list),
                      transactions: list,
                      waitingUnrecognized: {
                        for (final item in caught)
                          if (item.isWaiting &&
                              replaced.data?.contains(item.id) != true)
                            item.id,
                      },
                      unrecognized: caught,
                    ),
            );
          },
        ),
      ),
    ),
  );
}
