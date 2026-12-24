import '../assignment/assignment.dart';
import '../json_reader.dart';
import '../money/money.dart';

/// Something the feed warns about.
sealed class Warning {
  const Warning();

  factory Warning.fromJson(
    Object? json, [
    JsonPlace at = const JsonPlace('warning'),
  ]) => readObject(
    json,
    at,
    (fields) => switch (fields.required('type', readString)) {
      'silence' => Silence(
        deviceId: fields.required('deviceId', readUuid),
        package: fields.required('package', readString),
        appLabel: fields.required('appLabel', readString),
        days: fields.required('days', readInt),
      ),
      'notOnTrack' => NotOnTrack(fields.required('goalId', readUuid)),
      'duplicatesWaiting' => DuplicatesWaiting(
        fields.required('reviewItemIds', readList(readUuid)),
      ),
      'setAsideMoreThanBalance' => SetAsideMoreThanBalance(
        accountId: fields.required('accountId', readUuid),
        amount: fields.required('amount', readTotal),
      ),
      'undeposited' => Undeposited(
        target: fields.required('target', SavingsTarget.fromJson),
        amount: fields.required('amount', readTotal),
      ),
      'lineNotSet' => const LineNotSet(),
      'setAsideByRule' => SetAsideByRule(
        transactionId: fields.required('transactionId', readUuid),
        target: fields.required('target', SavingsTarget.fromJson),
        amount: fields.required('amount', readTotal),
      ),
      _ => throw fields.invalid('type'),
    },
  );

  Map<String, Object?> toJson() => switch (this) {
    Silence(:final deviceId, :final package, :final appLabel, :final days) => {
      'type': 'silence',
      'deviceId': deviceId,
      'package': package,
      'appLabel': appLabel,
      'days': days,
    },
    NotOnTrack(:final goalId) => {'type': 'notOnTrack', 'goalId': goalId},
    DuplicatesWaiting(:final reviewItemIds) => {
      'type': 'duplicatesWaiting',
      'reviewItemIds': reviewItemIds,
    },
    SetAsideMoreThanBalance(:final accountId, :final amount) => {
      'type': 'setAsideMoreThanBalance',
      'accountId': accountId,
      'amount': amount.toJson(),
    },
    Undeposited(:final target, :final amount) => {
      'type': 'undeposited',
      'target': target.toJson(),
      'amount': amount.toJson(),
    },
    LineNotSet() => {'type': 'lineNotSet'},
    SetAsideByRule(:final transactionId, :final target, :final amount) => {
      'type': 'setAsideByRule',
      'transactionId': transactionId,
      'target': target.toJson(),
      'amount': amount.toJson(),
    },
  };
}

/// No notifications of a banking app for [days] days.
class Silence extends Warning {
  const Silence({
    required this.deviceId,
    required this.package,
    required this.appLabel,
    required this.days,
  });

  final String deviceId;
  final String package;
  final String appLabel;
  final int days;
}

class NotOnTrack extends Warning {
  const NotOnTrack(this.goalId);

  final String goalId;
}

class DuplicatesWaiting extends Warning {
  const DuplicatesWaiting(this.reviewItemIds);

  final List<String> reviewItemIds;
}

class SetAsideMoreThanBalance extends Warning {
  const SetAsideMoreThanBalance({
    required this.accountId,
    required this.amount,
  });

  final String accountId;
  final Money amount;
}

class Undeposited extends Warning {
  const Undeposited({required this.target, required this.amount});

  final SavingsTarget target;
  final Money amount;
}

class LineNotSet extends Warning {
  const LineNotSet();
}

/// A transfer that a rule assigned, with the action "cancel assignment".
class SetAsideByRule extends Warning {
  const SetAsideByRule({
    required this.transactionId,
    required this.target,
    required this.amount,
  });

  final String transactionId;
  final SavingsTarget target;
  final Money amount;
}
