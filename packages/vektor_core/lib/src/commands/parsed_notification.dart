import '../json_reader.dart';
import '../money/money.dart';
import 'command.dart';

/// What a template has found in a notification: all that the server gets of it.
class ParsedNotification {
  const ParsedNotification({
    required this.amount,
    this.isHold = false,
    this.merchant,
    this.balance,
    this.balanceKind = BalanceKind.available,
  });

  factory ParsedNotification.fromJson(
    Object? json, [
    JsonPlace at = const JsonPlace('parsed'),
  ]) => readObject(
    json,
    at,
    (fields) => ParsedNotification(
      amount: fields.required('amount', readMoney),
      isHold: fields.required('isHold', readBool),
      merchant: fields.optional('merchant', readName),
      balance: fields.optional('balance', readMoney),
      balanceKind: fields.required('balanceKind', readEnum(BalanceKind.values)),
    ),
  );

  /// Below zero for an expense.
  final Money amount;
  final bool isHold;
  final String? merchant;

  /// After the transaction.
  final Money? balance;
  final BalanceKind balanceKind;

  Map<String, Object?> toJson() => {
    'amount': amount.toJson(),
    'isHold': isHold,
    'merchant': ?merchant,
    'balance': ?balance?.toJson(),
    'balanceKind': balanceKind.name,
  };
}
