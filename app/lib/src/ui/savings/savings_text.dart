import 'package:flutter/widgets.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/account.dart';
import '../day_text.dart';
import '../money_text.dart';
import '../plan/plan_item_text.dart';
import '../tone.dart';

String targetName(
  AppLocalizations texts,
  List<PlanItem> items,
  SavingsTarget target,
) => switch (target.itemId) {
  null => texts.savingsCushion,
  final id => potName(texts, items, id),
};

/// Of the goal or the cushion [itemId]. This device may not have it yet.
String potName(AppLocalizations texts, List<PlanItem> items, String itemId) {
  final item = items.where((item) => item.id == itemId).firstOrNull;
  final data = item?.versions
      .map((version) => version.data)
      .nonNulls
      .lastOrNull;

  return planDataName(texts, data) ?? texts.savingsUnnamed;
}

/// Whether the goal [item] is closed. This device knows it only from the feed,
/// which has the goals of the plan.
bool isClosedGoal(PlanItem item, FeedView? feed) =>
    feed != null &&
    item.made.firstOrNull?.data is Goal &&
    item.deletedFrom == null &&
    feed.savings.every((view) => view.itemId != item.id);

/// Whether one of the goals of [assignment] is closed: then the server refuses to
/// change it.
bool isOfClosedGoal(Assignment? assignment, FeedView? feed) {
  final goals = switch (assignment) {
    FromGoal(:final goalId) => [goalId],
    ToSavings(:final splits) => [
      for (final split in splits) ?split.target.itemId,
    ],
    _ => const <String>[],
  };

  return feed != null &&
      goals.any((id) => feed.savings.every((view) => view.itemId != id));
}

/// `Aug 15, also if income is cautious`.
String forecastText(
  BuildContext context,
  ForecastDates forecast, {
  required LocalDate today,
}) {
  final texts = AppLocalizations.of(context);
  final ForecastDates(:usual, :cautious) = forecast;
  String? text(LocalDate? day) =>
      day == null ? null : dayText(context, day, today: today);

  return switch ((text(usual), text(cautious))) {
    (null, _) => texts.savingsFar,
    (final usual?, final cautious?) when usual == cautious =>
      texts.savingsDateBoth(usual),
    (final usual?, final cautious) => texts.savingsDatesApart(
      usual,
      cautious ?? texts.savingsFar,
    ),
  };
}

/// Null for a goal that is simply on its way.
({String label, Tone tone})? statusOf(
  AppLocalizations texts,
  SavingsView view,
) => switch (view.status) {
  SavingsStatus.building =>
    view.target.itemId == null
        ? (label: texts.savingsBuilding, tone: Tone.info)
        : null,
  SavingsStatus.notOnTrack => (label: texts.savingsNotOnTrack, tone: Tone.bad),
  SavingsStatus.reached => (label: texts.savingsReached, tone: Tone.ok),
  SavingsStatus.deadlinePassed => (
    label: texts.savingsDeadline,
    tone: Tone.warn,
  ),
  SavingsStatus.full => (label: texts.savingsFull, tone: Tone.ok),
  SavingsStatus.recovering => (label: texts.savingsRecovering, tone: Tone.info),
};

/// Whether the contribution of this period is set aside. Null when there is
/// none.
({String label, Tone tone})? contributionOf(
  BuildContext context,
  SavingsView view,
) {
  final texts = AppLocalizations.of(context);
  if (view.contribution.minor == 0) return null;
  if (view.left.minor == 0) return (label: texts.savingsDone, tone: Tone.ok);

  return (
    label: view.deposited.minor > 0
        ? texts.savingsLeft(moneyText(context, view.left))
        : texts.savingsNotYet,
    tone: Tone.warn,
  );
}

/// What is reached with a payout. Null for a mark about something else.
({String label, Money accumulated})? savingsMarkOf(
  AppLocalizations texts,
  PayoutMark mark,
  List<PlanItem> items,
) => switch (mark) {
  GoalReached(:final goalId, :final accumulated) => (
    label: texts.payoutGoalReached(potName(texts, items, goalId)),
    accumulated: accumulated,
  ),
  CushionFull(:final accumulated) => (
    label: texts.payoutCushionFull,
    accumulated: accumulated,
  ),
  _ => null,
};

/// Why a goal is not on track.
String shortfallText(
  BuildContext context,
  ContributionShortfall? shortfall, {
  required LocalDate today,
}) {
  final texts = AppLocalizations.of(context);
  if (shortfall == null) return texts.potNoPayout;

  final ContributionShortfall(:payout, :left, :contribution) = shortfall;

  return texts.potShortfall(
    moneyText(context, left),
    dayText(context, payout, today: today),
    moneyText(context, contribution),
  );
}

String accountName(AppLocalizations texts, List<Account> accounts, String id) =>
    accounts.where((account) => account.id == id).firstOrNull?.name ??
    texts.transactionNoAccount;
