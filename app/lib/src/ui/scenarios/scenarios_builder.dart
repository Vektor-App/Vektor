import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/scenario.dart';
import '../../local/time_zone.dart';
import '../../local/user_data.dart';
import '../feed/feed_builder.dart';
import '../module_off_block.dart';

/// What the screens of the scenarios are drawn from.
class ScenariosData {
  const ScenariosData({
    required this.scenarios,
    required this.items,
    required this.shown,
    required this.isOn,
  });

  /// By name.
  final List<Scenario> scenarios;

  /// Of the plan, with all their versions.
  final List<PlanItem> items;
  final FeedData shown;

  /// The module.
  final bool isOn;

  LocalDate get today => dayOf(shown.now);

  /// Of the current period: what is before it cannot be applied. Null without
  /// one.
  LocalDate? get firstDay => shown.feed?.current.start;

  /// The day that a new change is offered from: the next payout, for a late one
  /// today.
  LocalDate get from {
    final next = shown.feed?.canSpend.nextExpectedPayout;

    return next == null || next.compareTo(today) < 0 ? today : next;
  }

  Scenario? scenario(String id) =>
      scenarios.where((scenario) => scenario.id == id).firstOrNull;

  /// Null while the scenario [id] is off.
  ScenarioLayer? layerOf(String id) =>
      shown.feed?.layers.where((layer) => layer.scenarioId == id).firstOrNull;
}

/// Gives them to [builder], null until they are read.
class ScenariosBuilder extends StatelessWidget {
  const ScenariosBuilder({
    required this.data,
    required this.timeZone,
    required this.builder,
    super.key,
  });

  final UserData data;

  /// Of the user.
  final String timeZone;
  final Widget Function(BuildContext context, ScenariosData? plan) builder;

  @override
  Widget build(BuildContext context) => StreamBuilder(
    stream: data.settings,
    builder: (_, settings) => StreamBuilder(
      stream: data.scenarios,
      builder: (_, scenarios) => StreamBuilder(
        stream: data.planItems,
        builder: (_, items) => FeedDataBuilder(
          data: data,
          timeZone: timeZone,
          builder: (context, shown) => builder(context, switch ((
            settings.data,
            scenarios.data,
            items.data,
            shown,
          )) {
            (final settings?, final scenarios?, final items?, final shown?) =>
              ScenariosData(
                scenarios: scenarios,
                items: items,
                shown: shown,
                isOn: settings.hasScenarios,
              ),
            _ => null,
          }),
        ),
      ),
    ),
  );
}

/// In place of what a screen of the scenarios shows, while their module is off
/// (UC-24).
class ScenariosOffBlock extends StatelessWidget {
  const ScenariosOffBlock({required this.data, super.key});

  final UserData data;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);

    return ModuleOffBlock(
      data: data,
      title: texts.moduleOff(texts.scenarios),
      text: texts.moduleOffText,
    );
  }
}
