import 'package:vektor_core/vektor_core.dart';

import '../../engine/period_calendar.dart';
import '../../engine/state_loader.dart';
import '../../engine/user_state.dart';
import '../../store/period_store.dart';
import '../../store/plan_store.dart';
import '../../store/scoped_db.dart';
import '../command_handler.dart';

/// The plan and its versions (UC-10). A version is never changed: each event
/// adds one with what was before it and after it.
class PlanHandler implements CommandHandler {
  PlanHandler(this._clock, this._random);

  final Clock _clock;
  final RandomSource _random;

  @override
  Future<Object?> handle(ScopedDb db, Command command) async {
    final state = await StateLoader.load(db);

    return switch (command) {
      AddPlanItem() => _add(db, state, command),
      RevisePlanItem() => _revise(db, state, command),
      DeletePlanItem() => _delete(db, state, command),
      UndoPlanVersion() => _undo(db, state, command),
      _ => throw ArgumentError.value(command, 'command'),
    };
  }

  Future<Object?> _add(
    ScopedDb db,
    UserState? state,
    AddPlanItem command,
  ) async {
    final AddPlanItem(:data, :effectiveFrom) = command;

    // The currency or the time zone is not set yet.
    if (state == null) throw DomainError.invalidPayload('payload.data');

    _checkDate(state, effectiveFrom);
    _checkData(state, data);

    if (_hasAnother(state, data, effectiveFrom)) {
      throw DomainError.invalidPayload('payload.kind');
    }

    final id = _random.uuid();
    await insertPlanItem(db, id: id, kind: data.type);
    final versionId = await _insertVersion(
      db,
      id,
      PlanVersionKind.added,
      effectiveFrom,
      reason: command.reason,
      data: data,
    );

    // The first schedule applies at once, a later one after the next payout
    // (UC-3.1).
    if (state.openPeriod case final period?
        when period.nextExpectedDate == null) {
      final item = PlanItem(
        id: id,
        versions: [
          PlanVersion(
            id: versionId,
            kind: PlanVersionKind.added,
            effectiveFrom: effectiveFrom,
            data: data,
          ),
        ],
      );
      final today = state.timeZone.dateOf(_clock.now());

      if (PeriodCalendar.firstPayout(item, today) case final date?) {
        await setNextExpected(db, period.id, date);
      }
    }

    return {'itemId': id};
  }

  Future<Object?> _revise(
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
    _checkData(state, data);

    await _insertVersion(
      db,
      item.id,
      PlanVersionKind.changed,
      effectiveFrom,
      reason: command.reason,
      was: was,
      data: data,
    );

    return null;
  }

  Future<Object?> _delete(
    ScopedDb db,
    UserState? state,
    DeletePlanItem command,
  ) async {
    final DeletePlanItem(:effectiveFrom) = command;
    final (item, was) = _find(state, command.itemId, effectiveFrom);

    if (item.made.first.data
        case Cushion() || PeopleLine() || ReserveAccount()) {
      throw const DomainError(DomainErrorCode.itemNotDeletable);
    }

    _checkDate(state!, effectiveFrom);

    await _insertVersion(
      db,
      item.id,
      PlanVersionKind.deleted,
      effectiveFrom,
      reason: command.reason,
      was: was,
    );
    await setPlanItemStatus(db, item.id, 'deleted');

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
    final data = before.at(last.effectiveFrom);

    // Since then the account may have been deleted, or another item of the kind
    // may have replaced a deleted one.
    if (before
            .contentFrom(last.effectiveFrom)
            .any((content) => _accountError(state!, content) != null) ||
        last.kind == PlanVersionKind.deleted &&
            _hasAnother(
              state!,
              item.made.first.data!,
              last.effectiveFrom,
              except: item.id,
            )) {
      throw _undoUnavailable;
    }

    await _insertVersion(
      db,
      item.id,
      PlanVersionKind.undo,
      last.effectiveFrom,
      was: item.at(last.effectiveFrom),
      data: data,
    );
    await setPlanItemStatus(
      db,
      item.id,
      before.made.isEmpty || before.deletedFrom != null ? 'deleted' : 'active',
    );

    // Without any schedule there is no next payout, as before the first one.
    if (state!.openPeriod case final period?
        when period.nextExpectedDate != null &&
            before.made.isEmpty &&
            last.data is IncomeSchedule &&
            !state.planItems.any(
              (other) =>
                  other.id != item.id &&
                  other.made.firstOrNull?.data is IncomeSchedule,
            )) {
      await setNextExpected(db, period.id, null);
    }

    return null;
  }

  /// Returns the id of the version.
  Future<String> _insertVersion(
    ScopedDb db,
    String itemId,
    PlanVersionKind kind,
    LocalDate effectiveFrom, {
    String? reason,
    PlanItemData? was,
    PlanItemData? data,
  }) async {
    final id = _random.uuid();
    await insertPlanVersion(
      db,
      id: id,
      itemId: itemId,
      kind: kind.name,
      effectiveFrom: effectiveFrom,
      reason: reason,
      was: was,
      data: data,
      at: _clock.now(),
    );

    return id;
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

  /// Whether the user has another item of the kind of [data] on [date] or later.
  /// Only payments, events and goals are lists.
  static bool _hasAnother(
    UserState state,
    PlanItemData data,
    LocalDate date, {
    String? except,
  }) =>
      data is! MandatoryPayment &&
      data is! YearlyEvent &&
      data is! Goal &&
      state.planItems.any(
        (item) =>
            item.id != except &&
            item.made.firstOrNull?.data?.type == data.type &&
            !_isDeletedOn(item, date),
      );
}
