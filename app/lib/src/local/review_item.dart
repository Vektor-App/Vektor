import 'account_transaction.dart';

/// A row of `review_items`: a large transaction or a difference that the user
/// decides about.
typedef ReviewItem = ({String id, String transactionId, bool isWaiting});

/// Throws an [Exception] if the row cannot be read, also for an item of another
/// kind: this version does not show it.
ReviewItem readReviewItem(Map<String, Object?> json) => switch (json) {
  {
    'id': final String id,
    'kind': 'large' || 'discrepancy',
    'status': final String status,
    'transaction_id': final String transactionId,
  } =>
    (id: id, transactionId: transactionId, isWaiting: status == 'waiting'),
  _ => throw const FormatException('Not an item with a transaction'),
};

/// By the id of the transaction the id of its item, in the order of
/// [transactions]: what waits for the user.
Map<String, String> waitingOf(
  List<ReviewItem> items,
  List<AccountTransaction> transactions,
) {
  final waiting = {
    for (final (:id, :transactionId, :isWaiting) in items)
      if (isWaiting) transactionId: id,
  };

  return {
    for (final transaction in transactions)
      transaction.id: ?waiting[transaction.id],
  };
}
