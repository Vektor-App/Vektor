import 'package:vektor_core/vektor_core.dart';

import '../../engine/time_zone.dart';
import '../../ledger/ingestor.dart';
import '../../store/account_store.dart';
import '../../store/ledger_store.dart';
import '../../store/scoped_db.dart';
import '../../store/settings_store.dart';
import '../../store/state_store.dart';
import '../command_handler.dart';

class LedgerHandler implements CommandHandler {
  LedgerHandler(this._clock, RandomSource random)
    : _ingestor = Ingestor(_clock, random);

  final Clock _clock;
  final Ingestor _ingestor;

  @override
  Future<Object?> handle(ScopedDb db, Command command) => switch (command) {
    RecordTransaction() => _recordTransaction(db, command),
    RecordBalance() => _recordBalance(db, command),
    _ => throw ArgumentError.value(command, 'command'),
  };

  Future<Object?> _recordTransaction(
    ScopedDb db,
    RecordTransaction command,
  ) async {
    final role = await _checkAccount(db, command.accountId, command.amount);

    if (command.amount.minor == 0) {
      throw const DomainError(DomainErrorCode.zeroAmount);
    }

    await _checkMoment(db, command.occurredAt, 'payload.occurredAt');

    if (command.replacesReviewItemId case final id?) {
      final status = await findUnrecognizedStatus(db, id);
      if (status == null) throw const DomainError(DomainErrorCode.notFound);

      // Another device may have entered the same notification.
      if (status != 'waiting') {
        throw const DomainError(DomainErrorCode.alreadyReviewed);
      }

      await setReviewed(db, id);
    }

    await _ingestor.recordTransaction(
      db,
      Incoming(
        accountId: command.accountId,
        currencyRole: role,
        amount: command.amount,
        occurredAt: command.occurredAt,
        source: BalanceSource.manual,
        intent: command.intent,
      ),
    );

    return null;
  }

  Future<Object?> _recordBalance(ScopedDb db, RecordBalance command) async {
    final role = await _checkAccount(db, command.accountId, command.amount);
    await _checkMoment(db, command.at, 'payload.at');

    await _ingestor.recordSnapshot(
      db,
      IncomingSnapshot(
        accountId: command.accountId,
        currencyRole: role,
        amount: command.amount,
        kind: command.kind,
        at: command.at,
        source: BalanceSource.manual,
      ),
    );

    return null;
  }

  /// The account takes entries, and [amount] is in its currency.
  Future<CurrencyRole> _checkAccount(
    ScopedDb db,
    String accountId,
    Money amount,
  ) async {
    final account = await findAccount(db, accountId);

    if (account == null || !account.isActive) {
      throw const DomainError(DomainErrorCode.notFound);
    }

    final settings = await loadSettings(db);
    final role = CurrencyRole.values.byName(account.currencyRole);

    if (role == CurrencyRole.second && !settings.hasSecondCurrency) {
      throw const DomainError(DomainErrorCode.secondCurrencyModuleOff);
    }

    final currency = switch (role) {
      CurrencyRole.primary => settings.primaryCurrency,
      CurrencyRole.second => settings.secondCurrency,
    };

    if (amount.currency.code != currency) {
      throw DomainError.invalidPayload('payload.amount');
    }

    return role;
  }

  /// [moment] is not later than today in the calendar of the user.
  Future<void> _checkMoment(ScopedDb db, DateTime moment, String field) async {
    final timeZone = (await loadFeedUser(db)).timeZone;
    if (timeZone == null) throw DomainError.invalidPayload(field);

    final zone = TimeZone(timeZone);

    if (zone.dateOf(moment).compareTo(zone.dateOf(_clock.now())) > 0) {
      throw const DomainError(DomainErrorCode.futureDate);
    }
  }
}
