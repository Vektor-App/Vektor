import 'package:vektor_core/vektor_core.dart';

import '../../store/account_store.dart';
import '../../store/scoped_db.dart';
import '../../store/settings_store.dart';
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
    final settings = await loadSettings(db);
    final currency = switch (command.currencyRole) {
      CurrencyRole.primary => settings.primaryCurrency,
      CurrencyRole.second when settings.hasSecondCurrency =>
        settings.secondCurrency,
      CurrencyRole.second => throw const DomainError(
        DomainErrorCode.secondCurrencyModuleOff,
      ),
    };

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

    if (!await accountExists(db, id)) {
      throw const DomainError(DomainErrorCode.notFound);
    }

    if (await accountHasTransactions(db, id)) {
      throw const DomainError(DomainErrorCode.accountHasTransactions);
    }

    await deleteAccount(db, id);

    return null;
  }
}
