import '../assignment/assignment.dart';
import '../json_reader.dart';
import '../time/local_date.dart';
import 'payout_view.dart';

/// The forecast under one scenario that is on (UC-19). The other numbers of the
/// feed are without it.
class ScenarioLayer {
  const ScenarioLayer({
    required this.scenarioId,
    required this.name,
    this.payouts = const [],
    this.goalDates = const [],
    this.notApplicable = const [],
  });

  factory ScenarioLayer.fromJson(
    Object? json, [
    JsonPlace at = const JsonPlace('layer'),
  ]) => readObject(
    json,
    at,
    (fields) => ScenarioLayer(
      scenarioId: fields.required('scenarioId', readUuid),
      name: fields.required('name', readName),
      payouts: fields.required('payouts', readList(LayerPayout.fromJson)),
      goalDates: fields.required('goalDates', readKnown(LayerDates.fromJson)),
      notApplicable: fields.required('notApplicable', readList(readInt)),
    ),
  );

  final String scenarioId;
  final String name;

  /// Empty like those of the feed, and when a sum is out of range.
  final List<LayerPayout> payouts;

  /// Of the goals and the cushion.
  final List<LayerDates> goalDates;

  /// Which changes of the scenario the layer is without, by their index.
  final List<int> notApplicable;

  Map<String, Object?> toJson() => {
    'scenarioId': scenarioId,
    'name': name,
    'payouts': [for (final payout in payouts) payout.toJson()],
    'goalDates': [for (final dates in goalDates) dates.toJson()],
    'notApplicable': notApplicable,
  };
}

/// What is left after the payout number [k], from 1 on.
class LayerPayout {
  const LayerPayout(this.k, this.freeBalance);

  factory LayerPayout.fromJson(
    Object? json, [
    JsonPlace at = const JsonPlace('payout'),
  ]) => readObject(
    json,
    at,
    (fields) => LayerPayout(
      fields.required('k', readInt),
      Corridor(
        usual: fields.required('usual', readTotal),
        cautious: fields.required('cautious', readTotal),
      ),
    ),
  );

  final int k;
  final Corridor freeBalance;

  Map<String, Object?> toJson() => {'k': k, ...freeBalance.toJson()};
}

/// As in `ForecastDates`: null is not earlier than in 12 payouts.
class LayerDates {
  const LayerDates(this.target, {this.usual, this.cautious});

  factory LayerDates.fromJson(
    Object? json, [
    JsonPlace at = const JsonPlace('dates'),
  ]) => readObject(
    json,
    at,
    (fields) => LayerDates(
      fields.required('target', SavingsTarget.fromJson),
      usual: fields.optional('usual', readDate),
      cautious: fields.optional('cautious', readDate),
    ),
  );

  final SavingsTarget target;
  final LocalDate? usual;
  final LocalDate? cautious;

  Map<String, Object?> toJson() => {
    'target': target.toJson(),
    'usual': ?usual?.toString(),
    'cautious': ?cautious?.toString(),
  };
}
