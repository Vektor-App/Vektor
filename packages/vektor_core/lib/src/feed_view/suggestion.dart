import '../json_reader.dart';
import '../time/local_date.dart';

/// Something the user can confirm with one action.
sealed class Suggestion {
  const Suggestion();

  factory Suggestion.fromJson(
    Object? json, [
    JsonPlace at = const JsonPlace('suggestion'),
  ]) => readObject(
    json,
    at,
    (fields) => switch (fields.required('type', readString)) {
      'payoutToConfirm' => PayoutToConfirm(
        fields.required('expectedDate', readDate),
        transactionId: fields.optional('transactionId', readUuid),
      ),
      'paymentMatch' => PaymentMatch(
        itemId: fields.required('itemId', readUuid),
        occurrence: fields.required('occurrence', readDate),
        transactionId: fields.required('transactionId', readUuid),
      ),
      'delayedPayoutCandidate' => DelayedPayoutCandidate(
        fields.required('transactionId', readUuid),
      ),
      _ => throw fields.invalid('type'),
    },
  );

  Map<String, Object?> toJson() => switch (this) {
    PayoutToConfirm(:final expectedDate, :final transactionId) => {
      'type': 'payoutToConfirm',
      'expectedDate': '$expectedDate',
      'transactionId': ?transactionId,
    },
    PaymentMatch(:final itemId, :final occurrence, :final transactionId) => {
      'type': 'paymentMatch',
      'itemId': itemId,
      'occurrence': '$occurrence',
      'transactionId': transactionId,
    },
    DelayedPayoutCandidate(:final transactionId) => {
      'type': 'delayedPayoutCandidate',
      'transactionId': transactionId,
    },
  };
}

class PayoutToConfirm extends Suggestion {
  const PayoutToConfirm(this.expectedDate, {this.transactionId});

  final LocalDate expectedDate;

  /// The inflow that looks like the payout.
  final String? transactionId;
}

/// The transaction looks like the payment of a plan item.
class PaymentMatch extends Suggestion {
  const PaymentMatch({
    required this.itemId,
    required this.occurrence,
    required this.transactionId,
  });

  final String itemId;
  final LocalDate occurrence;
  final String transactionId;
}

/// "Is this the delayed payout?"
class DelayedPayoutCandidate extends Suggestion {
  const DelayedPayoutCandidate(this.transactionId);

  final String transactionId;
}
