import 'package:vektor_core/vektor_core.dart';

import '../../engine/state_loader.dart';
import '../../store/account_store.dart';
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
    DeleteAccount() => _delete(db, command),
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

  Future<Object?> _delete(ScopedDb db, DeleteAccount command) async {
    final id = command.accountId;

    if (await findAccount(db, id) == null) {
      throw const DomainError(DomainErrorCode.notFound);
    }

    if (await accountHasTransactions(db, id)) {
      throw const DomainError(DomainErrorCode.accountHasTransactions);
    }

    await _checkPlan(db, id);

    await deleteAccount(db, id);

    return null;
  }

  /// The plan items and the transfer rules on the account have to be moved to
  /// another one first (UC-25.1). The refusal lists their ids.
  Future<void> _checkPlan(ScopedDb db, String accountId) async {
    final state = await StateLoader.load(db);
    // There is no plan before the currency and the time zone are set.
    if (state == null) return;

    final today = state.timeZone.dateOf(_clock.now());
    final savings = <String>[];
    final others = <String>[];

    for (final item in state.planItems) {
      final content = item.contentFrom(today);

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
