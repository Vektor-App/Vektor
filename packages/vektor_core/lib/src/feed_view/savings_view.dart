import '../assignment/assignment.dart';
import '../json_reader.dart';
import '../money/money.dart';
import '../time/local_date.dart';

/// The status of a goal or of the cushion. A goal that is on its way is
/// [building] too.
enum SavingsStatus {
  building,
  notOnTrack,
  reached,
  deadlinePassed,
  full,
  recovering,
}

/// A goal or the emergency cushion (UC-6). The name and the kind are in the
/// replica.
class SavingsView {
  const SavingsView({
    required this.itemId,
    required this.target,
    required this.accountId,
    required this.accumulated,
    required this.size,
    this.date,
    required this.contribution,
    this.planned,
    required this.deposited,
    this.fromOutside,
    required this.left,
    this.payoutsLeft,
    this.forecast,
    this.shortfall,
    required this.status,
  });

  factory SavingsView.fromJson(
    Object? json, [
    JsonPlace at = const JsonPlace('savings'),
  ]) => readObject(
    json,
    at,
    (fields) => SavingsView(
      itemId: fields.required('itemId', readUuid),
      target: fields.required('target', SavingsTarget.fromJson),
      accountId: fields.required('accountId', readUuid),
      accumulated: fields.required('accumulated', readTotal),
      size: fields.required('size', readTotal),
      date: fields.optional('date', readDate),
      contribution: fields.required('contribution', readTotal),
      planned: fields.optional('planned', readTotal),
      deposited: fields.required('deposited', readTotal),
      fromOutside: fields.optional('fromOutside', readTotal),
      left: fields.required('left', readTotal),
      payoutsLeft: fields.optional('payoutsLeft', readInt),
      forecast: fields.optional('forecast', ForecastDates.fromJson),
      shortfall: fields.optional('shortfall', ContributionShortfall.fromJson),
      status: fields.required('status', readEnum(SavingsStatus.values)),
    ),
  );

  /// The plan item, also of the cushion.
  final String itemId;
  final SavingsTarget target;
  final String accountId;

  /// Not below 0.
  final Money accumulated;

  /// The amount of the goal or the size of the cushion.
  final Money size;

  /// Of a goal "by a date".
  final LocalDate? date;

  /// Planned for the current period. The initial one has none: 0.
  final Money contribution;

  /// [contribution] without the changes of this period only. An older server
  /// does not send it.
  final Money? planned;

  /// The transfers of the current period, without [fromOutside].
  final Money deposited;

  /// The money of the current period that is not from an own account. It is in
  /// [accumulated] and does not lower [left]. Null: there is none.
  final Money? fromOutside;

  /// The undeposited part of [contribution]. "Can spend" is without it.
  final Money left;

  /// Of a goal "by a date": the payouts up to its date, with the one that
  /// opened the current period.
  final int? payoutsLeft;

  /// When [accumulated] gets to [size]. Null when there is no forecast.
  final ForecastDates? forecast;

  /// The first payout that has too little for the contribution of a goal "by a
  /// date", if the income is cautious.
  final ContributionShortfall? shortfall;
  final SavingsStatus status;

  Map<String, Object?> toJson() => {
    'itemId': itemId,
    'target': target.toJson(),
    'accountId': accountId,
    'accumulated': accumulated.toJson(),
    'size': size.toJson(),
    'date': ?date?.toString(),
    'contribution': contribution.toJson(),
    'planned': ?planned?.toJson(),
    'deposited': deposited.toJson(),
    'fromOutside': ?fromOutside?.toJson(),
    'left': left.toJson(),
    'payoutsLeft': ?payoutsLeft,
    'forecast': ?forecast?.toJson(),
    'shortfall': ?shortfall?.toJson(),
    'status': status.name,
  };
}

/// The date of the payout that brings the last contribution, or the day of the
/// forecast when the contribution of the current period is enough. Null: not
/// earlier than in 12 payouts.
class ForecastDates {
  const ForecastDates({this.usual, this.cautious});

  factory ForecastDates.fromJson(
    Object? json, [
    JsonPlace at = const JsonPlace('forecast'),
  ]) => readObject(
    json,
    at,
    (fields) => ForecastDates(
      usual: fields.optional('usual', readDate),
      cautious: fields.optional('cautious', readDate),
    ),
  );

  final LocalDate? usual;
  final LocalDate? cautious;

  Map<String, Object?> toJson() => {
    'usual': ?usual?.toString(),
    'cautious': ?cautious?.toString(),
  };
}

/// What a change of a goal or of the cushion did to its forecast, at the moment
/// of the change (UC-10.4). Null: there was no item or no forecast.
class GoalDates {
  const GoalDates({this.before, this.after});

  factory GoalDates.fromJson(
    Object? json, [
    JsonPlace at = const JsonPlace('goalDates'),
  ]) => readObject(
    json,
    at,
    (fields) => GoalDates(
      before: fields.optional('before', ForecastDates.fromJson),
      after: fields.optional('after', ForecastDates.fromJson),
    ),
  );

  final ForecastDates? before;
  final ForecastDates? after;

  Map<String, Object?> toJson() => {
    'before': ?before?.toJson(),
    'after': ?after?.toJson(),
  };
}

class ContributionShortfall {
  const ContributionShortfall({
    required this.payout,
    required this.left,
    required this.contribution,
  });

  factory ContributionShortfall.fromJson(
    Object? json, [
    JsonPlace at = const JsonPlace('shortfall'),
  ]) => readObject(
    json,
    at,
    (fields) => ContributionShortfall(
      payout: fields.required('payout', readDate),
      left: fields.required('left', readTotal),
      contribution: fields.required('contribution', readTotal),
    ),
  );

  final LocalDate payout;

  /// Of the cautious income after all that ranks higher, not below 0.
  final Money left;
  final Money contribution;

  Map<String, Object?> toJson() => {
    'payout': '$payout',
    'left': left.toJson(),
    'contribution': contribution.toJson(),
  };
}
