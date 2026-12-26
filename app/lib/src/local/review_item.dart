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

/// A row of `review_items`: a notification that was caught and not understood.
/// Its text is only on the device that caught it.
typedef UnrecognizedItem = ({
  String id,
  bool isWaiting,
  bool isDismissed,

  /// The app had no account when it came.
  bool isUnbound,
  String package,
  String deviceId,
  String deviceName,
  String sourceRef,
  DateTime postedAt,
});

/// Throws an [Exception] if the row cannot be read, also for an item of another
/// kind.
UnrecognizedItem readUnrecognizedItem(Map<String, Object?> json) =>
    switch (json) {
      {
        'id': final String id,
        'kind': 'unrecognized',
        'status': final String status,
        'reason': final String? reason,
        'package': final String package,
        'device_id': final String deviceId,
        'device_name': final String deviceName,
        'source_ref': final String sourceRef,
        'posted_at': final String postedAt,
      } =>
        (
          id: id,
          isWaiting: status == 'waiting',
          isDismissed: status == 'dismissed',
          isUnbound: reason == 'unbound',
          package: package,
          deviceId: deviceId,
          deviceName: deviceName,
          sourceRef: sourceRef,
          postedAt: DateTime.parse(postedAt),
        ),
      _ => throw const FormatException('Not an unrecognized notification'),
    };
