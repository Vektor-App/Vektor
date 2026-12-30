import 'package:vektor_core/vektor_core.dart';

import '../../engine/balance_calculator.dart';
import '../../engine/plan_resolver.dart';
import '../../engine/state_loader.dart';
import '../../engine/user_state.dart' show UserState;
import '../../store/account_store.dart';
import '../../store/plan_store.dart' show insertPlanVersion, restorePlanItem;
import '../../store/savings_store.dart';
import '../../store/scoped_db.dart';
import '../../store/settings_store.dart';
import '../account_currency.dart';
import '../command_handler.dart';

class AccountsHandler implements CommandHandler {
  AccountsHandler(this._clock, this._random);

  final Clock _clock;
  final RandomSource _random;

  @override
  Future<Object?> handle(ScopedDb db, Command command) => switch (command) {
    CreateAccount() => _create(db, command),
    ArchiveAccount() => _archive(db, command),
    DeleteAccount() => _delete(db, command),
    RestoreArchived() => _restore(db, command),
    _ => throw ArgumentError.value(command, 'command'),
  };

  Future<Object?> _create(ScopedDb db, CreateAccount command) async {
    final currency = accountCurrency(
      await loadSettings(db),
      command.currencyRole,
    );

    if (command.balance.currency.code != currency) {
      throw DomainError.invalidPayload('payload.balance');
    }

    final id = _random.uuid();
    await insertAccount(
      db,
      id: id,
      name: command.name,
      type: command.type.name,
      currencyRole: command.currencyRole.name,
    );
    final now = _clock.now();
    await insertSnapshot(
      db,
      id: _random.uuid(),
      accountId: id,
      amount: command.balance.minor,
      kind: BalanceKind.available.name,
      source: BalanceSource.manual.name,
      at: now,
      recordedAt: now,
    );

    return {'accountId': id};
  }

  /// Its transactions stay, and so do those that wait in the review and its
  /// holds (UC-25.1).
  Future<Object?> _archive(ScopedDb db, ArchiveAccount command) async {
    final ArchiveAccount(accountId: id, :balanceConfirmed) = command;
    final account = await findAccount(db, id);

    if (account == null || !account.isActive) {
      throw const DomainError(DomainErrorCode.notFound);
    }

    await _checkModule(db, id);
    await _checkPlan(db, id);

    final state = await StateLoader.load(
      db,
      role: CurrencyRole.values.byName(account.currencyRole),
    );
    // Before the time zone is set, its balance is not known.
    if (state == null) throw DomainError.invalidPayload('payload.accountId');

    final balance = BalanceCalculator.current(state, id)?.available;

    if (balance != null && balance.minor != 0 && !balanceConfirmed) {
      throw DomainError(DomainErrorCode.balanceNotZero, {
        'amount': balance.toJson(),
      });
    }

    await archiveAccount(db, id, at: _clock.now());

    return null;
  }

  Future<Object?> _restore(ScopedDb db, RestoreArchived command) async {
    final RestoreArchived(:kind, archivedId: id, :accountId) = command;

    switch (kind) {
      case ArchivedKind.account:
        await _checkModule(db, id);

        if (!await restoreAccount(db, id)) {
          throw const DomainError(DomainErrorCode.notFound);
        }
      case ArchivedKind.goal:
        await _restoreGoal(db, id, accountId);
      case ArchivedKind.counterparty:
        throw ArgumentError.value(command, 'command');
    }

    return null;
  }

  /// With [accountId] the goal is on this account from now on, as after a change
  /// of the plan.
  Future<void> _restoreGoal(ScopedDb db, String id, String? accountId) async {
    final state = await StateLoader.load(db);
    final item = state?.planItems
        .where((item) => item.id == id && item.isArchived)
        .firstOrNull;
    if (item == null) throw const DomainError(DomainErrorCode.notFound);

    final day = PlanResolver.dayOf(state!, state.timeZone.dateOf(_clock.now()));
    // What is planned for later has an account of its own.
    final content = {
      day: ?item.at(day),
      for (final version in item.versions)
        if (version.effectiveFrom.compareTo(day) > 0)
          version.effectiveFrom: ?version.data,
    };

    for (final MapEntry(key: from, value: data) in content.entries) {
      final was = data as Goal;
      final account = accountId ?? was.accountId;
      _checkSavingsAccount(state, account);
      if (account == was.accountId) continue;

      await insertPlanVersion(
        db,
        id: _random.uuid(),
        itemId: id,
        kind: PlanVersionKind.changed.name,
        effectiveFrom: from,
        was: was,
        data: Goal(
          name: was.name,
          accountId: account,
          kind: was.kind,
          target: was.target,
          date: was.date,
          contribution: was.contribution,
        ),
        at: _clock.now(),
      );
    }

    await restorePlanItem(db, id);
  }

  static void _checkSavingsAccount(UserState state, String id) {
    final savings = [
      for (final account in state.activeAccounts)
        if (account.type == AccountType.savings) account.id,
    ];

    if (savings.isEmpty) {
      throw const DomainError(DomainErrorCode.needsSavingsAccount);
    }

    if (!savings.contains(id)) {
      throw DomainError.invalidPayload('payload.accountId');
    }
  }

  Future<Object?> _delete(ScopedDb db, DeleteAccount command) async {
    final id = command.accountId;

    if (await findAccount(db, id) == null) {
      throw const DomainError(DomainErrorCode.notFound);
    }

    if (await accountHasTransactions(db, id)) {
      throw const DomainError(DomainErrorCode.accountHasTransactions);
    }

    await _checkModule(db, id);
    await _checkPlan(db, id);

    await deleteAccount(db, id);

    return null;
  }

  /// An account in the second currency is hidden while its module is off.
  static Future<void> _checkModule(ScopedDb db, String accountId) async {
    if (await findAccount(db, accountId) case final account?) {
      accountCurrency(
        await loadSettings(db),
        CurrencyRole.values.byName(account.currencyRole),
      );
    }
  }

  /// The plan items and the transfer rules on the account have to be moved to
  /// another one first (UC-25.1). The refusal lists their ids.
  Future<void> _checkPlan(ScopedDb db, String accountId) async {
    final state = await StateLoader.load(db);
    // There is no plan before the currency and the time zone are set.
    if (state == null) return;

    // Until a late payout is confirmed, the plan before it is in force.
    final day = PlanResolver.dayOf(state, state.timeZone.dateOf(_clock.now()));
    final savings = <String>[];
    final others = <String>[];

    for (final item in state.planItems) {
      final content = item.contentFrom(day);

      if (content.any(
        (data) => switch (data) {
          Goal(accountId: final id) ||
          Cushion(accountId: final id) ||
          ReserveAccount(accountId: final id) => id == accountId,
          _ => false,
        },
      )) {
        savings.add(item.id);
      }

      if (content.any(
        (data) => switch (data) {
          IncomeSchedule(accountId: final id) ||
          MandatoryPayment(accountId: final id) => id == accountId,
          _ => false,
        },
      )) {
        others.add(item.id);
      }
    }

    for (final (:id, :rule) in await loadTransferRules(db, state.currency)) {
      if (rule.toAccountId == accountId || rule.fromAccountId == accountId) {
        others.add(id);
      }
    }

    if (savings.isNotEmpty) {
      throw DomainError(DomainErrorCode.accountHasSavings, {'list': savings});
    }

    if (others.isNotEmpty) {
      throw DomainError(DomainErrorCode.accountInUse, {'list': others});
    }
  }
}
