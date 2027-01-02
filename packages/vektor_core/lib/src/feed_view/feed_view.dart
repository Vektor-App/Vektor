import '../json_reader.dart';
import '../money/money.dart';
import '../time/local_date.dart';
import 'allocation_view.dart';
import 'can_spend_view.dart';
import 'debt_view.dart';
import 'hints_view.dart';
import 'payment_view.dart';
import 'payout_view.dart';
import 'reserve_view.dart';
import 'savings_view.dart';
import 'scenario_layer.dart';
import 'shared_view.dart';
import 'suggestion.dart';
import 'warning.dart';

/// Everything the main screen shows, computed by the server.
///
/// An older app reads the feed of a newer server and the other way round, so
/// every field added after the first version is optional here.
class FeedView {
  const FeedView({
    required this.rev,
    required this.computedFor,
    required this.current,
    required this.canSpend,
    this.payouts = const [],
    this.savings = const [],
    this.debts = const [],
    this.shared = const [],
    this.warnings = const [],
    this.suggestions = const [],
    this.hints = const HintsView(),
    this.layers = const [],
    this.provisional = false,
  });

  factory FeedView.fromJson(
    Object? json, [
    JsonPlace at = const JsonPlace('feed'),
  ]) => readObject(
    json,
    at,
    (fields) => FeedView(
      rev: fields.required('rev', readInt),
      computedFor: fields.required('computedFor', readDate),
      current: fields.required('current', CurrentPeriodView.fromJson),
      canSpend: fields.required('canSpend', CanSpendView.fromJson),
      payouts:
          fields.optional('payouts', readList(PayoutView.fromJson)) ?? const [],
      savings:
          fields.optional('savings', readKnown(SavingsView.fromJson)) ??
          const [],
      debts: fields.optional('debts', readList(DebtView.fromJson)) ?? const [],
      shared:
          fields.optional('shared', readList(SharedView.fromJson)) ?? const [],
      warnings:
          fields.optional('warnings', readKnown(Warning.fromJson)) ?? const [],
      suggestions:
          fields.optional('suggestions', readKnown(Suggestion.fromJson)) ??
          const [],
      hints: fields.optional('hints', HintsView.fromJson) ?? const HintsView(),
      layers:
          fields.optional('layers', readList(ScenarioLayer.fromJson)) ??
          const [],
    ),
  );

  /// The state of the data it was computed from.
  final int rev;

  /// "Today" in the time zone of the user.
  final LocalDate computedFor;
  final CurrentPeriodView current;
  final CanSpendView canSpend;

  /// The next 12. Empty without a payout schedule or an expected income.
  final List<PayoutView> payouts;

  /// The goals and the cushion of the plan, also those that start later.
  final List<SavingsView> savings;

  /// Of the people with debt records, whether something is open or not.
  final List<DebtView> debts;

  /// Of the joint payers with records in the ledger.
  final List<SharedView> shared;
  final List<Warning> warnings;
  final List<Suggestion> suggestions;
  final HintsView hints;

  /// Of the scenarios that are on.
  final List<ScenarioLayer> layers;

  /// With records that the server does not have yet. Only on the device.
  final bool provisional;

  Map<String, Object?> toJson() => {
    'rev': rev,
    'computedFor': '$computedFor',
    'current': current.toJson(),
    'canSpend': canSpend.toJson(),
    'payouts': [for (final payout in payouts) payout.toJson()],
    'savings': [for (final view in savings) view.toJson()],
    'debts': [for (final debt in debts) debt.toJson()],
    'shared': [for (final view in shared) view.toJson()],
    'warnings': [for (final warning in warnings) warning.toJson()],
    'suggestions': [for (final suggestion in suggestions) suggestion.toJson()],
    'hints': hints.toJson(),
    'layers': [for (final layer in layers) layer.toJson()],
  };
}

enum PeriodKind { initial, regular }

/// The period ends with [CanSpendView.nextExpectedPayout].
class CurrentPeriodView {
  const CurrentPeriodView({
    this.kind,
    this.start,
    this.balances = const [],
    this.archivedBalances = const [],
    this.reviewCount = 0,
    this.everydaySpent,
    this.everydayLeft,
    this.payments = const [],
    this.reserve,
    this.allocation,
  });

  factory CurrentPeriodView.fromJson(
    Object? json, [
    JsonPlace at = const JsonPlace('current'),
  ]) => readObject(
    json,
    at,
    (fields) => CurrentPeriodView(
      kind: fields.optional('kind', readEnum(PeriodKind.values)),
      start: fields.optional('start', readDate),
      balances:
          fields.optional('balances', readList(BalanceView.fromJson)) ??
          const [],
      archivedBalances:
          fields.optional('archivedBalances', readList(BalanceView.fromJson)) ??
          const [],
      reviewCount: fields.optional('reviewCount', readInt) ?? 0,
      everydaySpent: fields.optional('everydaySpent', readTotal),
      everydayLeft: fields.optional('everydayLeft', readTotal),
      payments:
          fields.optional('payments', readKnown(PaymentView.fromJson)) ??
          const [],
      reserve: fields.optional('reserve', ReserveView.fromJson),
      allocation: fields.optional('allocation', AllocationView.fromJson),
    ),
  );

  /// Null, like [start], until the initial setup is done.
  final PeriodKind? kind;
  final LocalDate? start;

  /// Of the active accounts. Those in the second currency are last and in no sum
  /// (UC-21), and not here while their module is off.
  final List<BalanceView> balances;

  /// Of the archived ones, in the same way. They are in no sum.
  final List<BalanceView> archivedBalances;

  /// The items that wait in the "review" queue.
  final int reviewCount;

  /// The actual everyday spending since the start. Negative when more came back
  /// than was spent. Null until the initial setup is done.
  final Money? everydaySpent;

  /// The unspent part of the everyday spending. "Can spend" still has it, the
  /// forecast starts without it. Null when no everyday spending is planned.
  final Money? everydayLeft;

  /// The mandatory payments of the period, whatever their mark, by date. While
  /// the payout is late, also those after it: they can be paid in advance.
  final List<PaymentView> payments;

  /// Null until the "for people and the unexpected" line is set.
  final ReserveView? reserve;

  /// How the payout that opened the period covers its plan. Null in the initial
  /// period.
  final AllocationView? allocation;

  Map<String, Object?> toJson() => {
    'kind': ?kind?.name,
    'start': ?start?.toString(),
    'balances': [for (final balance in balances) balance.toJson()],
    'archivedBalances': [
      for (final balance in archivedBalances) balance.toJson(),
    ],
    'reviewCount': reviewCount,
    'everydaySpent': ?everydaySpent?.toJson(),
    'everydayLeft': ?everydayLeft?.toJson(),
    'payments': [for (final payment in payments) payment.toJson()],
    'reserve': ?reserve?.toJson(),
    'allocation': ?allocation?.toJson(),
  };
}

enum BalanceSource { notification, statement, manual }

class BalanceView {
  const BalanceView({
    required this.accountId,
    required this.available,
    this.posted,
    required this.source,
    required this.asOf,
    required this.holds,
    this.besides,
    this.firstAt,
  });

  factory BalanceView.fromJson(
    Object? json, [
    JsonPlace at = const JsonPlace('balance'),
  ]) => readObject(
    json,
    at,
    (fields) => BalanceView(
      accountId: fields.required('accountId', readUuid),
      available: fields.required('available', readTotal),
      posted: fields.optional('posted', readTotal),
      source: fields.required('source', readEnum(BalanceSource.values)),
      asOf: fields.required('asOf', readMoment),
      holds: fields.required('holds', readTotal),
      besides: fields.optional('besides', readTotal),
      firstAt: fields.optional('firstAt', readMoment),
    ),
  );

  final String accountId;
  final Money available;

  /// Known only when the last balance snapshot is a posted one.
  final Money? posted;

  /// Of the last balance snapshot, like [asOf].
  final BalanceSource source;

  /// For a statement, the last second of its day.
  final DateTime asOf;

  /// The sum of the open holds with its sign: negative for expenses. It is
  /// already part of [available].
  final Money holds;

  /// How much more than by [available] "can spend" changes when the account goes
  /// to the archive, or for an archived one, when it is back. Null when it does
  /// not, also from a server of an older version.
  final Money? besides;

  /// Of the first balance of the account, as [asOf]: what is not after it is in
  /// no everyday spending. Null from a server of an older version.
  final DateTime? firstAt;

  Map<String, Object?> toJson() => {
    'accountId': accountId,
    'available': available.toJson(),
    'posted': ?posted?.toJson(),
    'source': source.name,
    'asOf': asOf.toIso8601String(),
    'holds': holds.toJson(),
    'besides': ?besides?.toJson(),
    'firstAt': ?firstAt?.toIso8601String(),
  };
}
