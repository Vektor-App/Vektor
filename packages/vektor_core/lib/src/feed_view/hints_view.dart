import '../json_reader.dart';
import '../money/money.dart';

/// Amounts the app proposes from the history. They change nothing themselves.
class HintsView {
  const HintsView({
    this.everyday = const Hint(),
    this.line = const Hint(),
    this.cushionSize,
  });

  factory HintsView.fromJson(
    Object? json, [
    JsonPlace at = const JsonPlace('hints'),
  ]) => readObject(
    json,
    at,
    (fields) => HintsView(
      everyday: fields.optional('everyday', Hint.fromJson) ?? const Hint(),
      line: fields.optional('line', Hint.fromJson) ?? const Hint(),
      cushionSize: fields.optional('cushionSize', readTotal),
    ),
  );

  final Hint everyday;

  /// Of the "for people and the unexpected" line.
  final Hint line;

  /// Null when the server has not computed it.
  final Money? cushionSize;

  Map<String, Object?> toJson() => {
    'everyday': everyday.toJson(),
    'line': line.toJson(),
    'cushionSize': ?cushionSize?.toJson(),
  };
}

class Hint {
  const Hint({this.amount, this.periods = 0});

  factory Hint.fromJson(
    Object? json, [
    JsonPlace at = const JsonPlace('hint'),
  ]) => readObject(
    json,
    at,
    (fields) => Hint(
      amount: fields.optional('amount', readTotal),
      periods: fields.optional('periods', readInt) ?? 0,
    ),
  );

  /// Null — not enough data.
  final Money? amount;

  /// The number of closed periods it is the average of.
  final int periods;

  Map<String, Object?> toJson() => {
    'amount': ?amount?.toJson(),
    'periods': periods,
  };
}
