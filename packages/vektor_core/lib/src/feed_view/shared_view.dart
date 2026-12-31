import '../json_reader.dart';
import '../money/money.dart';

/// What is between the user and a joint payer (UC-23), also in a ledger that can
/// only be read. It is in no other sum.
class SharedView {
  const SharedView({required this.pairId, required this.balance});

  factory SharedView.fromJson(
    Object? json, [
    JsonPlace at = const JsonPlace('shared'),
  ]) => readObject(
    json,
    at,
    (fields) => SharedView(
      pairId: fields.required('pairId', readUuid),
      balance: fields.required('balance', readTotal),
    ),
  );

  final String pairId;

  /// Above zero the other one owes the user, below zero the user owes.
  final Money balance;

  Map<String, Object?> toJson() => {
    'pairId': pairId,
    'balance': balance.toJson(),
  };
}
