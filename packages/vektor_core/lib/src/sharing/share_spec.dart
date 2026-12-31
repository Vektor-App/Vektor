import '../json_reader.dart';
import '../money/money.dart';

/// How the two of a pair share an expense (UC-23), as one of them sees it.
sealed class ShareSpec {
  const ShareSpec();

  factory ShareSpec.fromJson(
    Object? json, [
    JsonPlace at = const JsonPlace('shares'),
  ]) => readObject(
    json,
    at,
    (fields) => switch (fields.required('type', readString)) {
      'equal' => const EqualShares(),
      'percent' => PercentShares(fields.required('own', _readPercent)),
      'amounts' => AmountShares(
        own: fields.required('own', readAmount),
        partner: fields.required('partner', readAmount),
      ),
      _ => throw fields.invalid('type'),
    },
  );

  Map<String, Object?> toJson() => switch (this) {
    EqualShares() => {'type': 'equal'},
    PercentShares(:final own) => {'type': 'percent', 'own': own},
    AmountShares(:final own, :final partner) => {
      'type': 'amounts',
      'own': own.toJson(),
      'partner': partner.toJson(),
    },
  };
}

class EqualShares extends ShareSpec {
  const EqualShares();
}

/// The other one has the rest of the 100.
class PercentShares extends ShareSpec {
  const PercentShares(this.own);

  final int own;
}

/// Only of one record: together they are its amount.
class AmountShares extends ShareSpec {
  const AmountShares({required this.own, required this.partner});

  final Money own;
  final Money partner;
}

int _readPercent(Object? json, JsonPlace at) {
  final percent = readInt(json, at);

  return percent < 0 || percent > 100 ? throw at.invalid() : percent;
}
