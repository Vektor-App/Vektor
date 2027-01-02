import 'package:vektor_core/vektor_core.dart';

/// A row of `scenarios` in the replica (UC-19).
typedef Scenario = ({
  String id,
  String name,

  /// Its layer is over the forecast.
  bool isEnabled,
  List<ScenarioChange> changes,
});

/// Throws an [Exception] if the row cannot be read.
Scenario readScenario(Map<String, Object?> json) => switch (json) {
  {
    'id': final String id,
    'name': final String name,
    'enabled': final bool isEnabled,
    'changes': final List<Object?> changes,
  } =>
    (
      id: id,
      name: name,
      isEnabled: isEnabled,
      changes: [for (final change in changes) ScenarioChange.fromJson(change)],
    ),
  _ => throw const FormatException('Not a scenario'),
};
