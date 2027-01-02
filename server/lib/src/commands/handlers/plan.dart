import 'package:vektor_core/vektor_core.dart';

import '../../engine/can_spend_calculator.dart';
import '../../engine/forecaster.dart';
import '../../engine/period_calendar.dart';
import '../../engine/savings_ledger.dart';
import '../../engine/state_loader.dart';
import '../../engine/user_state.dart';
import '../../ledger/savings_move.dart';
import '../../store/period_store.dart';
import '../../store/plan_store.dart';
import '../../store/savings_store.dart';
import '../../store/scoped_db.dart';
import '../command_handler.dart';
import '../deviation_setter.dart';

/// The plan and its versions (UC-10). A version is never changed: each event
/// adds one with what was before it and after it.
class PlanHandler implements CommandHandler {
  PlanHandler(this._clock, this._random)
    : _move = SavingsMove(_clock, _random),
      _deviations = DeviationSetter(_random);

  final Clock _clock;
  final RandomSource _random;
  final SavingsMove _move;
  final DeviationSetter _deviations;

  @override
  Future<Object?> handle(ScopedDb db, Command command) async {
    final state = await StateLoader.load(db);

    return switch (command) {
      AddPlanItem() => _add(
        db,
        state,
        command,
      ).then((item) => {'itemId': item.id}),
      RevisePlanItem() => _revise(db, state, command).then((_) => null),
      DeletePlanItem() => _delete(db, state, command),
      UndoPlanVersion() => _undo(db, state, command),
      SetDeviation() => _deviate(db, state, command),
      _ => throw ArgumentError.value(command, 'command'),
    };
  }

  /// Adds and revises items. Each command is for the plan after the one before
  /// it, which is not loaded again.
  Future<void> handleAll(
    ScopedDb db,
    UserState state,
    List<Command> commands,
  ) async {
    var changed = state;

    for (final command in commands) {
      final item = switch (command) {
        AddPlanItem() => await _add(db, changed, command),
        RevisePlanItem() => await _revise(db, changed, command),
        _ => throw ArgumentError.value(command, 'command'),
      };
      changed = changed.withPlanItem(item);
    }
  }

  /// Returns the new item.
  Future<PlanItem> _add(
    ScopedDb db,
    UserState? state,
    AddPlanItem command,
  ) async {
    final AddPlanItem(:data, :effectiveFrom, :opening) = command;

    // The currency or the time zone is not set yet.
    if (state == null) throw DomainError.invalidPayload('payload.data');

    _checkDate(state, effectiveFrom);
    _checkSavings(state, data);
    _checkData(state, data);
    if (opening != null) _checkOpening(state, data, opening);

    final version = PlanVersion(
      id: _random.uuid(),
      kind: PlanVersionKind.added,
      effectiveFrom: effectiveFrom,
      data: data,
    );
    final item = PlanItem(id: _random.uuid(), versions: [version]);

    if (_overlapsAnother(state, item)) {
      throw DomainError.invalidPayload('payload.kind');
    }

    final event = opening == null
        ? null
        : SavingsEvent(
            kind: SavingsEventKind.opening,
            target: _targetOf(item)!,
            amount: opening,
            at: _clock.now(),
          );

    await insertPlanItem(db, id: item.id, kind: data.type);
    await _insertVersion(
      db,
      item.id,
      version,
      reason: command.reason,
      goalDates: _goalDates(state, item, event),
    );
    if (event != null) {
      await _insertOpening(db, event, was: Money(0, state.currency));
    }

    if (data is IncomeSchedule) await _updateNextPayout(db, state, item);

    return item;
  }

  /// Returns the item with its new version.
  Future<PlanItem> _revise(
    ScopedDb db,
    UserState? state,
    RevisePlanItem command,
  ) async {
    final RevisePlanItem(:data, :effectiveFrom) = command;
    final (item, was) = _find(state, command.itemId, effectiveFrom);

    if (data.type != item.made.first.data!.type) {
      throw DomainError.invalidPayload('payload.data.type');
    }

    _checkDate(state!, effectiveFrom);
    _checkSavings(state, data, was);
    _checkData(state, data);

    final version = PlanVersion(
      id: _random.uuid(),
      kind: PlanVersionKind.changed,
      effectiveFrom: effectiveFrom,
      data: data,
    );
    final revised = _with(item, version);

    // It would start before the end of the one that it has replaced.
    if (_overlapsAnother(state, revised)) {
      throw DomainError.invalidPayload('payload.effectiveFrom');
    }

    await _insertVersion(
      db,
      item.id,
      version,
      reason: command.reason,
      was: was,
      goalDates: _goalDates(state, revised),
    );

    if (data is IncomeSchedule) await _updateNextPayout(db, state, revised);

    return revised;
  }

  Future<Object?> _delete(
    ScopedDb db,
    UserState? state,
    DeletePlanItem command,
  ) async {
    final DeletePlanItem(:effectiveFrom, :moveTo, :reason) = command;
    final (item, was) = _find(state, command.itemId, effectiveFrom);

    if (item.made.first.data
        case Cushion() || PeopleLine() || ReserveAccount()) {
      throw const DomainError(DomainErrorCode.itemNotDeletable);
    }

    _checkDate(state!, effectiveFrom);

    if (item.made.first.data is Goal) {
      final today = state.timeZone.dateOf(_clock.now());

      // The money moves now, and the goal would ask for it again until its end.
      if (effectiveFrom.compareTo(today) > 0 && _hasMoney(state, item)) {
        throw DomainError.invalidPayload('payload.effectiveFrom');
      }

      await _move.empty(db, state, item.id, moveTo, reason: reason);
    } else if (moveTo != null) {
      throw DomainError.invalidPayload('payload.moveTo');
    }

    final version = PlanVersion(
      id: _random.uuid(),
      kind: PlanVersionKind.deleted,
      effectiveFrom: effectiveFrom,
    );
    await _insertVersion(
      db,
      item.id,
      version,
      reason: command.reason,
      was: was,
      goalDates: _goalDates(state, _with(item, version)),
    );
    await setPlanItemStatus(db, item.id, 'deleted');

    if (item.made.first.data is IncomeSchedule) {
      await _updateNextPayout(db, state, _with(item, version));
    }

    return null;
  }

  Future<Object?> _undo(
    ScopedDb db,
    UserState? state,
    UndoPlanVersion command,
  ) async {
    final item = _item(state, command.itemId);
    final last = item?.made.lastOrNull;

    if (item == null) throw const DomainError(DomainErrorCode.notFound);

    // Another device may have undone it already: a second undo must not cancel
    // the version before it.
    if (last == null || last.id != command.versionId || last.isFixed) {
      throw _undoUnavailable;
    }

    final before = PlanItem(
      id: item.id,
      versions: item.made.sublist(0, item.made.length - 1),
    );

    // Since then the account may have been deleted, or another item of the kind
    // may have replaced a deleted one.
    if (before
            .contentFrom(last.effectiveFrom)
            .any((content) => _accountError(state!, content) != null) ||
        _overlapsAnother(state!, before) ||
        before.made.isEmpty && _isUsed(state, item)) {
      throw _undoUnavailable;
    }

    // The money is free again, also for another cushion.
    if (_targetOf(item) case final target? when before.made.isEmpty) {
      final opening = SavingsLedger.openingOf(state, target);

      if (opening.minor > 0) {
        await _insertOpening(
          db,
          SavingsEvent(
            kind: SavingsEventKind.opening,
            target: target,
            amount: Money(0, state.currency) - opening,
            at: _clock.now(),
          ),
          was: opening,
        );
      }
    }

    await _insertVersion(
      db,
      item.id,
      PlanVersion(
        id: _random.uuid(),
        kind: PlanVersionKind.undo,
        effectiveFrom: last.effectiveFrom,
        data: before.at(last.effectiveFrom),
      ),
      was: item.at(last.effectiveFrom),
      goalDates: _goalDates(state, before),
    );
    await setPlanItemStatus(
      db,
      item.id,
      before.made.isEmpty || before.deletedFrom != null ? 'deleted' : 'active',
    );

    if (item.made.first.data is IncomeSchedule) {
      await _updateNextPayout(db, state, before);
    }

    return null;
  }

  /// Of the period that was open for the user: what was meant for a closed one is
  /// not for the next.
  Future<Object?> _deviate(
    ScopedDb db,
    UserState? state,
    SetDeviation command,
  ) async {
    final SetDeviation(:periodId, :item, :change, :reason) = command;
    final period = state?.periods
        .where((period) => period.id == periodId)
        .firstOrNull;

    if (period == null) throw const DomainError(DomainErrorCode.notFound);

    if (period.end != null) {
      throw const DomainError(DomainErrorCode.closedPeriodsNotRewritten);
    }

    final today = state!.timeZone.dateOf(_clock.now());

    if (change is ExtraContribution) {
      await _deviations.addToContribution(
        db,
        state,
        today,
        item,
        change.amount,
        reason: reason,
      );
    } else {
      await _deviations.set(db, state, today, item, change, reason: reason);
    }

    return null;
  }

  /// The next payout stays when a schedule that has started changes (UC-3.1).
  /// It is set when there is none yet, and found again when the schedule
  /// [changed] was planned for later or no longer has a day in force.
  Future<void> _updateNextPayout(
    ScopedDb db,
    UserState state,
    PlanItem changed,
  ) async {
    final period = state.openPeriod;

    if (period == null) return;

    final today = state.timeZone.dateOf(_clock.now());
    final next = period.nextExpectedDate;
    final was = _item(state, changed.id);
    final others = state.planItems.where(
      (item) =>
          item.id != changed.id &&
          item.made.firstOrNull?.data is IncomeSchedule,
    );
    final isStarted =
        was != null && _hasStarted(was, today) && _hasStarted(changed, today);
    final isOwn = was != null && next != null && _pays(was, next);

    if (next != null &&
        (isStarted ||
            others.any(
              (item) =>
                  _hasStarted(item, today) && (_pays(item, next) || !isOwn),
            ))) {
      return;
    }

    // One that is confirmed already has come before its day.
    final confirmed = state.payouts.lastOrNull?.dates.expected;
    final from = confirmed != null && confirmed.compareTo(today) >= 0
        ? dayAfter(confirmed)
        : today;
    final date = PeriodCalendar.firstPayout([...others, changed], from);

    if (date != next) await setNextExpected(db, period.id, date);
  }

  Future<void> _insertVersion(
    ScopedDb db,
    String itemId,
    PlanVersion version, {
    String? reason,
    PlanItemData? was,
    GoalDates? goalDates,
  }) => insertPlanVersion(
    db,
    id: version.id,
    itemId: itemId,
    kind: version.kind.name,
    effectiveFrom: version.effectiveFrom,
    reason: reason,
    was: was,
    data: version.data,
    goalDates: goalDates,
    at: _clock.now(),
  );

  Future<void> _insertOpening(
    ScopedDb db,
    SavingsEvent event, {
    required Money was,
  }) => insertSavingsEvent(
    db,
    id: _random.uuid(),
    target: event.target,
    kind: 'opening',
    amount: event.amount,
    was: was,
    at: event.at,
  );

  /// The forecast of a goal or of the cushion before and after the change to
  /// [changed], which comes with [event] (UC-10.4). Null for other items and
  /// without a forecast.
  GoalDates? _goalDates(
    UserState state,
    PlanItem changed, [
    SavingsEvent? event,
  ]) {
    final before = _forecast(state, changed.id);
    final after = _forecast(state.withPlanItem(changed, event), changed.id);

    return before == null && after == null
        ? null
        : GoalDates(before: before, after: after);
  }

  ForecastDates? _forecast(UserState state, String itemId) {
    final data = _item(state, itemId)?.made.firstOrNull?.data;
    if (data is! Goal && data is! Cushion) return null;

    final counted = state.counted;
    final now = _clock.now();
    final today = counted.timeZone.dateOf(now);

    try {
      final (_, savings) = Forecaster.forecast(
        counted,
        CanSpendCalculator.compute(counted, now),
        Forecaster.everydayLeft(counted, today),
        today,
      );

      return savings
          .where((view) => view.itemId == itemId)
          .firstOrNull
          ?.forecast;
    } on MoneyOutOfRange {
      // The feed has no numbers either, the plan is saved all the same.
      return null;
    }
  }

  static const _undoUnavailable = DomainError(DomainErrorCode.undoUnavailable);

  /// The item to change from [date], with its content on this date. Nothing is
  /// left to change after a deletion.
  static (PlanItem, PlanItemData?) _find(
    UserState? state,
    String id,
    LocalDate date,
  ) {
    final item = _item(state, id);

    if (item == null || item.made.isEmpty || _isDeletedOn(item, date)) {
      throw const DomainError(DomainErrorCode.notFound);
    }

    return (item, item.at(date));
  }

  static PlanItem? _item(UserState? state, String id) => state?.planItems
      .where((item) => item.id == id && !item.isArchived)
      .firstOrNull;

  static bool _isDeletedOn(PlanItem item, LocalDate date) =>
      item.deletedFrom != null && item.deletedFrom!.compareTo(date) <= 0;

  /// Closed periods show the plan that was in force then (UC-10.3). Before the
  /// end of the setup there is no period.
  static void _checkDate(UserState state, LocalDate effectiveFrom) {
    final start = state.openPeriod?.start;

    if (start != null && effectiveFrom.compareTo(start) < 0) {
      throw const DomainError(DomainErrorCode.closedPeriodsNotRewritten);
    }
  }

  /// Without the item its money would be nowhere.
  static bool _hasMoney(UserState state, PlanItem item) {
    final target = _targetOf(item);

    return target != null && SavingsLedger.accumulated(state, target).minor > 0;
  }

  /// Something besides the opening amount, which goes with the item, has
  /// changed its money, also when that is the same again.
  static bool _isUsed(UserState state, PlanItem item) {
    final target = _targetOf(item);

    return target != null &&
        (state.deposits.any((deposit) => deposit.amountFor(target) != null) ||
            state.savingsEvents.any(
              (event) =>
                  event.target == target &&
                  event.kind != SavingsEventKind.opening,
            ));
  }

  static SavingsTarget? _targetOf(PlanItem item) =>
      switch (item.made.first.data) {
        Goal() => SavingsTarget.goal(item.id),
        Cushion() => SavingsTarget.cushion,
        _ => null,
      };

  /// It is on the account already and is not set aside for anything else.
  void _checkOpening(UserState state, PlanItemData data, Money opening) {
    final accountId = switch (data) {
      Goal(:final accountId) || Cushion(:final accountId) => accountId,
      _ => throw ArgumentError.value(data, 'data'),
    };
    final free = opening.currency == state.currency
        ? SavingsLedger.freeOn(
            state,
            accountId,
            state.timeZone.dateOf(_clock.now()),
          )
        : null;

    if (free == null || opening.minor > free.minor) {
      throw DomainError.invalidPayload('payload.opening');
    }
  }

  /// A goal and the cushion need a savings account, and a goal a date that is
  /// not over. One that is over stays when something else changes in [was].
  void _checkSavings(UserState state, PlanItemData data, [PlanItemData? was]) {
    if ((data is Goal || data is Cushion) &&
        !state.activeAccounts.any(
          (account) => account.type == AccountType.savings,
        )) {
      throw const DomainError(DomainErrorCode.needsSavingsAccount);
    }

    final today = state.timeZone.dateOf(_clock.now());

    if (data case Goal(:final date?)
        when date.compareTo(today) < 0 && !(was is Goal && was.date == date)) {
      throw const DomainError(DomainErrorCode.goalDateInPast);
    }
  }

  /// What [PlanItemData.validate] cannot know.
  static void _checkData(UserState state, PlanItemData data) {
    for (final (field, amount) in _amounts(data)) {
      if (amount.currency != state.currency) {
        throw DomainError.invalidPayload('payload.data.$field');
      }
    }

    if (_accountError(state, data) case final error?) throw error;

    if (data is Priorities) {
      for (final PriorityRef(:itemId) in data.order) {
        final goal = itemId == null ? null : _item(state, itemId);

        if (itemId != null &&
            (goal?.made.firstOrNull?.data is! Goal ||
                goal?.deletedFrom != null)) {
          throw const DomainError(DomainErrorCode.notFound);
        }
      }
    }
  }

  static List<(String, Money)> _amounts(PlanItemData data) => switch (data) {
    ExpectedIncome(:final usual, :final cautious) => [
      ('usual', usual.amount()),
      ('cautious', cautious.amount()),
    ],
    MandatoryPayment(:final amount) ||
    EverydaySpending(:final amount) ||
    YearlyEvent(:final amount) ||
    PeopleLine(:final amount) => [('amount', amount)],
    Goal(:final target, :final contribution) => [
      ('target', target),
      if (contribution != null) ('contribution', contribution),
    ],
    Cushion(:final size, :final contribution) => [
      ('size', size),
      ('contribution', contribution),
    ],
    IncomeSchedule() || ReserveAccount() || Priorities() => const [],
  };

  /// The account of [data] is an active one in the primary currency. Savings are
  /// on a savings account, the reserve is on an everyday one (UC-5, UC-6).
  static DomainError? _accountError(UserState state, PlanItemData data) {
    final (id, type) = switch (data) {
      IncomeSchedule(:final accountId) ||
      MandatoryPayment(:final accountId) => (accountId, null),
      ReserveAccount(:final accountId) => (accountId, AccountType.everyday),
      Goal(:final accountId) ||
      Cushion(:final accountId) => (accountId, AccountType.savings),
      _ => (null, null),
    };
    if (id == null) return null;

    final account = state.activeAccounts
        .where((account) => account.id == id)
        .firstOrNull;
    if (account == null) return const DomainError(DomainErrorCode.notFound);

    return type == null || account.type == type
        ? null
        : DomainError.invalidPayload('payload.data.accountId');
  }

  static PlanItem _with(PlanItem item, PlanVersion version) =>
      PlanItem(id: item.id, versions: [...item.made, version]);

  /// Not when the creation is undone or the deletion is not after the start.
  static bool _isEverInForce(PlanItem item) =>
      item.versions.any((version) => version.data != null);

  static bool _hasStarted(PlanItem item, LocalDate today) =>
      _isEverInForce(item) &&
      item.versions.first.effectiveFrom.compareTo(today) <= 0;

  /// Whether [date] is a payout of a version of the schedule [item].
  static bool _pays(PlanItem item, LocalDate date) => item.made.any(
    (version) => switch (version.data) {
      final IncomeSchedule data =>
        PeriodCalendar.firstExpected(data, date) == date,
      _ => false,
    },
  );

  /// Whether [item] is in force on one day with another item of its kind. Only
  /// payments, events and goals are lists.
  static bool _overlapsAnother(UserState state, PlanItem item) {
    final data = item.made.firstOrNull?.data;

    return data is! MandatoryPayment &&
        data is! YearlyEvent &&
        data is! Goal &&
        _isEverInForce(item) &&
        state.planItems.any(
          (other) =>
              other.id != item.id &&
              other.made.firstOrNull?.data?.type == data?.type &&
              _isEverInForce(other) &&
              !_isDeletedOn(other, item.versions.first.effectiveFrom) &&
              !_isDeletedOn(item, other.versions.first.effectiveFrom),
        );
  }
}
