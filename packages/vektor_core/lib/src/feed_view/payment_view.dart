import '../json_reader.dart';
import '../money/money.dart';
import '../plan/payment_mark.dart';
import '../time/local_date.dart';

/// A mandatory payment that the user can mark now (UC-4).
class PaymentView {
  const PaymentView({
    required this.itemId,
    required this.occurrence,
    required this.amount,
    required this.mark,
    this.transactionId,
  });

  factory PaymentView.fromJson(
    Object? json, [
    JsonPlace at = const JsonPlace('payment'),
  ]) => readObject(
    json,
    at,
    (fields) => PaymentView(
      itemId: fields.required('itemId', readUuid),
      occurrence: fields.required('occurrence', readDate),
      amount: fields.required('amount', readTotal),
      mark: fields.required('mark', readEnum(PaymentMark.values)),
      transactionId: fields.optional('transactionId', readUuid),
    ),
  );

  /// The plan item. The name is in the replica.
  final String itemId;

  /// From the next expected payout on, it belongs to the next period.
  final LocalDate occurrence;

  /// Of the plan, with the deviation of this period. Not negative, unlike the
  /// lines of "can spend".
  final Money amount;
  final PaymentMark mark;

  /// What it was paid with, if the user has said it.
  final String? transactionId;

  Map<String, Object?> toJson() => {
    'itemId': itemId,
    'occurrence': '$occurrence',
    'amount': amount.toJson(),
    'mark': mark.name,
    'transactionId': ?transactionId,
  };
}
