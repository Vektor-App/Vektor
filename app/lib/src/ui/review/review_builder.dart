import 'package:flutter/widgets.dart';

import '../../local/account_transaction.dart';
import '../../local/duplicate.dart';
import '../../local/review_item.dart';
import '../../local/user_data.dart';

/// What waits for the user, see [waitingOf], with all transactions, all
/// notifications that were not recognized, all possible duplicates and the
/// records of both.
typedef ReviewData = ({
  Map<String, String> waiting,
  List<AccountTransaction> transactions,
  Set<String> waitingUnrecognized,
  List<UnrecognizedItem> unrecognized,
  List<DuplicatePair> pairs,
  List<TransactionRecord> records,
});

/// [id] is of a transaction, or of the item of a notification or of a possible
/// duplicate.
bool isWaiting(ReviewData review, String? id) =>
    review.waiting.containsKey(id) ||
    review.waitingUnrecognized.contains(id) ||
    review.pairs.any((pair) => pair.item.isWaiting && pair.item.id == id);

int waitingCount(ReviewData review) =>
    review.waiting.length +
    review.waitingUnrecognized.length +
    review.pairs.where((pair) => pair.item.isWaiting).length;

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
          builder: (_, replaced) => StreamBuilder(
            stream: data.records,
            builder: (_, records) => StreamBuilder(
              stream: data.duplicates,
              builder: (context, duplicates) => builder(context, switch ((
                items.data,
                transactions.data,
                unrecognized.data,
                records.data,
                duplicates.data,
              )) {
                (
                  final items?,
                  final list?,
                  final caught?,
                  final records?,
                  final duplicates?,
                ) =>
                  (
                    waiting: waitingOf(items, list),
                    transactions: list,
                    waitingUnrecognized: {
                      for (final item in caught)
                        if (item.isWaiting &&
                            replaced.data?.contains(item.id) != true)
                          item.id,
                    },
                    unrecognized: caught,
                    pairs: pairsOf(duplicates, records),
                    records: records,
                  ),
                _ => null,
              }),
            ),
          ),
        ),
      ),
    ),
  );
}
