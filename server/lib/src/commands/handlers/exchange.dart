import 'package:vektor_core/vektor_core.dart';

import '../../engine/time_zone.dart';
import '../../ledger/assignment_service.dart';
import '../../ledger/ingestor.dart';
import '../../store/account_store.dart';
import '../../store/exchange_store.dart';
import '../../store/ledger_store.dart';
import '../../store/scoped_db.dart';
import '../../store/settings_store.dart';
import '../../store/state_store.dart';
import '../account_currency.dart';
import '../command_handler.dart';

/// Money of one currency for money of the other one (UC-21).
class ExchangeHandler implements CommandHandler<RecordExchange> {
  ExchangeHandler(this._clock, this._random)
    : _ingestor = Ingestor(_clock, _random),
      _assignments = AssignmentService(_clock, _random);

  final Clock _clock;
  final RandomSource _random;
  final Ingestor _ingestor;
  final AssignmentService _assignments;

  @override
  Future<Object?> handle(ScopedDb db, RecordExchange command) async {
    final settings = await loadSettings(db);

    if (!settings.hasSecondCurrency) {
      throw DomainError.moduleDisabled(Module.secondCurrency);
    }

    final RecordExchange(:from, :to, :date) = command;

    if ((from.amount, to.amount) case (final gave?, final got?)) {
      final fromRole = await _checkSide(db, settings, from, 'payload.from');
      final toRole = await _checkSide(db, settings, to, 'payload.to');

      if (fromRole == toRole) {
        throw DomainError.invalidPayload('payload.to.accountId');
      }

      await _checkDecided(db, [
        ?from.transactionId,
        ?to.transactionId,
      ], isFirstAnswer: command.expectStatus == ExpectedStatus.waiting);
      final debit = await _checkTransaction(
        db,
        from,
        'payload.from',
        isExpense: true,
      );
      final credit = await _checkTransaction(
        db,
        to,
        'payload.to',
        isExpense: false,
      );
      final (first, second) = fromRole == CurrencyRole.primary
          ? (debit, credit)
          : (credit, debit);
      final known = first ?? second;
      final zone = await _checkDate(db, date);

      if (known != null && known.occurredOn != date) {
        throw DomainError.invalidPayload('payload.date');
      }

      final id = _random.uuid();
      await insertExchange(
        db,
        id: id,
        fromAccount: from.accountId,
        fromAmount: gave.minor,
        toAccount: to.accountId,
        toAmount: got.minor,
        date: date,
      );
      final at = known?.occurredAt ?? _momentOn(date, zone);

      for (final (side, role, amount) in [
        (from, fromRole, Money(-gave.minor, gave.currency)),
        (to, toRole, got),
      ]) {
        if (side.transactionId case final transactionId?) {
          await _assignments.choose(db, transactionId, Exchange(id));
          continue;
        }

        final entered = await _ingestor.recordTransaction(
          db,
          Incoming(
            accountId: side.accountId,
            currencyRole: role,
            amount: amount,
            occurredAt: at,
            source: BalanceSource.manual,
            purpose: (assignment: Exchange(id), otherAccountId: null),
          ),
        );
        // Also when it waits as a possible duplicate.
        await setExchangeSide(db, id, entered);
      }

      return {'exchangeId': id};
    }

    throw const DomainError(DomainErrorCode.exchangeNeedsBothAmounts);
  }

  /// The account takes entries, and the amount is in its currency.
  static Future<CurrencyRole> _checkSide(
    ScopedDb db,
    Settings settings,
    ExchangeSide side,
    String field,
  ) async {
    final account = await findAccount(db, side.accountId);

    if (account == null || !account.isActive) {
      throw const DomainError(DomainErrorCode.notFound);
    }

    final role = CurrencyRole.values.byName(account.currencyRole);

    if (side.amount!.currency.code != accountCurrency(settings, role)) {
      throw DomainError.invalidPayload('$field.amount');
    }

    return role;
  }

  /// None of the transactions [ids] is a side of an exchange: the other side
  /// would lose it without being shown. The first answer is only for what has
  /// none. The refusal names them: the app was asked about one of them only.
  static Future<void> _checkDecided(
    ScopedDb db,
    List<String> ids, {
    required bool isFirstAnswer,
  }) async {
    final decided = <String>[];

    for (final id in ids) {
      final was = await findAssignment(db, id);
      if (was is Exchange || was != null && isFirstAnswer) decided.add(id);
    }

    if (decided.isNotEmpty) {
      throw DomainError(DomainErrorCode.alreadyReviewed, {'list': decided});
    }
  }

  /// The user has seen the same transaction, and it can be this side. Null when
  /// it is still to be recorded.
  static Future<StoredTransaction?> _checkTransaction(
    ScopedDb db,
    ExchangeSide side,
    String field, {
    required bool isExpense,
  }) async {
    final id = side.transactionId;
    if (id == null) return null;

    final transaction = await findTransaction(db, id);
    if (transaction == null) throw const DomainError(DomainErrorCode.notFound);

    if (transaction.accountId != side.accountId) {
      throw DomainError.invalidPayload('$field.accountId');
    }

    if (transaction.amount < 0 != isExpense) {
      throw DomainError.invalidPayload('$field.transactionId');
    }

    if (transaction.amount.abs() != side.amount!.minor) {
      throw DomainError.invalidPayload('$field.amount');
    }

    return transaction;
  }

  Future<TimeZone> _checkDate(ScopedDb db, LocalDate date) async {
    final name = (await loadFeedUser(db)).timeZone;
    if (name == null) throw DomainError.invalidPayload('payload.date');

    final zone = TimeZone(name);

    if (date.compareTo(zone.dateOf(_clock.now())) > 0) {
      throw const DomainError(DomainErrorCode.futureDate);
    }

    return zone;
  }

  DateTime _momentOn(LocalDate date, TimeZone zone) {
    final now = _clock.now();

    return zone.dateOf(now) == date
        ? now
        : zone.startOf(date).add(const Duration(hours: 12));
  }
}
