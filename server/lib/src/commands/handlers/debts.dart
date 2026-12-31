import 'package:vektor_core/vektor_core.dart';

import '../../engine/time_zone.dart';
import '../../ledger/assignment_service.dart';
import '../../ledger/ingestor.dart';
import '../../store/account_store.dart';
import '../../store/debt_store.dart';
import '../../store/ledger_store.dart';
import '../../store/scoped_db.dart';
import '../../store/settings_store.dart';
import '../../store/state_store.dart';
import '../command_handler.dart';

/// The debts with people outside the app (UC-20).
class DebtsHandler implements CommandHandler {
  DebtsHandler(this._clock, this._random)
    : _ingestor = Ingestor(_clock, _random),
      _assignments = AssignmentService(_clock, _random);

  final Clock _clock;
  final RandomSource _random;
  final Ingestor _ingestor;
  final AssignmentService _assignments;

  @override
  Future<Object?> handle(ScopedDb db, Command command) async {
    if (!(await loadSettings(db)).hasDebts) {
      throw const DomainError(DomainErrorCode.moduleDisabled);
    }

    return switch (command) {
      SaveCounterparty() => _save(db, command),
      ArchiveCounterparty(:final counterpartyId) => _setArchived(
        db,
        counterpartyId,
        at: _clock.now(),
      ),
      RestoreArchived(:final archivedId) => _setArchived(
        db,
        archivedId,
        at: null,
      ),
      DeleteCounterparty(:final counterpartyId) => _delete(db, counterpartyId),
      RecordDebt() => _record(db, command),
      EditDebtRecord() => _edit(db, command),
      DeleteDebtRecord(:final recordId) => _deleteRecord(db, recordId),
      _ => throw ArgumentError.value(command, 'command'),
    };
  }

  Future<Object?> _save(ScopedDb db, SaveCounterparty command) async {
    final SaveCounterparty(:counterpartyId, :name) = command;
    final id = counterpartyId ?? _random.uuid();

    if (counterpartyId == null) {
      await insertCounterparty(db, id: id, name: name);
    } else if (!await renameCounterparty(db, id, name)) {
      throw const DomainError(DomainErrorCode.notFound);
    }

    return {'counterpartyId': id};
  }

  static Future<Object?> _setArchived(
    ScopedDb db,
    String id, {
    required DateTime? at,
  }) async {
    if (!await setCounterpartyArchived(db, id, at: at)) {
      throw const DomainError(DomainErrorCode.notFound);
    }

    return null;
  }

  static Future<Object?> _delete(ScopedDb db, String id) async {
    final found = await findCounterparty(db, id);
    if (found == null) throw const DomainError(DomainErrorCode.notFound);

    if (found.balance != 0) {
      throw const DomainError(DomainErrorCode.counterpartyHasBalance);
    }

    if (found.records > 0) {
      throw const DomainError(DomainErrorCode.counterpartyHasRecords);
    }

    await deleteCounterparty(db, id);

    return null;
  }

  Future<Object?> _record(ScopedDb db, RecordDebt command) async {
    final RecordDebt(
      :counterpartyId,
      :kind,
      :amount,
      :date,
      :transactionId,
      :accountId,
    ) = command;
    await _checkPerson(db, counterpartyId);
    await _checkAmount(db, amount);
    final zone = await _checkDate(db, date);

    if (transactionId != null) await _checkTransaction(db, command);
    if (accountId != null) await _checkAccount(db, accountId);

    final id = _random.uuid();
    await insertDebtRecord(
      db,
      id: id,
      counterpartyId: counterpartyId,
      kind: kind,
      amount: amount.minor,
      date: date,
      expectedDate: command.expectedDate,
    );
    final purpose = Debt(id);

    if (transactionId != null) {
      await _assignments.choose(db, transactionId, purpose);
    }

    final now = _clock.now();
    final entered = accountId == null
        ? null
        : await _ingestor.recordTransaction(
            db,
            Incoming(
              accountId: accountId,
              currencyRole: CurrencyRole.primary,
              amount: kind.isGiven
                  ? Money(-amount.minor, amount.currency)
                  : amount,
              occurredAt: zone.dateOf(now) == date
                  ? now
                  : zone.startOf(date).add(const Duration(hours: 12)),
              source: BalanceSource.manual,
              purpose: (assignment: purpose, otherAccountId: null),
            ),
          );
    // Also when it waits as a possible duplicate.
    if (entered != null) await setDebtTransaction(db, id, entered);

    return {'recordId': id, 'transactionId': ?entered ?? transactionId};
  }

  /// The user has seen the same transaction, and it fits the kind.
  static Future<void> _checkTransaction(ScopedDb db, RecordDebt command) async {
    final id = command.transactionId!;
    final transaction = await findTransaction(db, id);
    if (transaction == null) throw const DomainError(DomainErrorCode.notFound);

    if (command.expectStatus == ExpectedStatus.waiting &&
        !await AssignmentService.isEventInReview(db, id)) {
      throw const DomainError(DomainErrorCode.alreadyReviewed);
    }

    if (transaction.amount < 0 != command.kind.isGiven) {
      throw DomainError.invalidPayload('payload.kind');
    }

    if (transaction.amount.abs() != command.amount.minor) {
      throw DomainError.invalidPayload('payload.amount');
    }

    if (transaction.occurredOn != command.date) {
      throw DomainError.invalidPayload('payload.date');
    }
  }

  static Future<void> _checkAccount(ScopedDb db, String id) async {
    final account = await findAccount(db, id);

    if (account == null || !account.isActive) {
      throw const DomainError(DomainErrorCode.notFound);
    }

    if (account.currencyRole != CurrencyRole.primary.name) {
      throw DomainError.invalidPayload('payload.accountId');
    }
  }

  Future<Object?> _edit(ScopedDb db, EditDebtRecord command) async {
    final EditDebtRecord(recordId: id, :counterpartyId, :kind, :amount, :date) =
        command;
    final record = await _find(db, id);
    await _checkPerson(db, counterpartyId);

    // They are those of the transaction.
    if (record.transactionId != null) {
      if (amount != null) throw DomainError.invalidPayload('payload.amount');

      if (date != null) throw DomainError.invalidPayload('payload.date');

      if (kind.isGiven != record.kind.isGiven) {
        throw DomainError.invalidPayload('payload.kind');
      }
    } else {
      if (amount == null) throw DomainError.invalidPayload('payload.amount');

      if (date == null) throw DomainError.invalidPayload('payload.date');

      await _checkAmount(db, amount);
      await _checkDate(db, date);
    }

    await updateDebtRecord(
      db,
      id,
      counterpartyId: counterpartyId,
      kind: kind,
      amount: amount?.minor,
      date: date,
      expectedDate: command.expectedDate,
    );

    return null;
  }

  /// Its transaction stays without a purpose: a large one waits in the review
  /// again, else it is everyday spending.
  Future<Object?> _deleteRecord(ScopedDb db, String id) async {
    final record = await _find(db, id);

    if (record.transactionId case final transactionId?) {
      final assignment = await findAssignment(db, transactionId);

      // One that waits as a possible duplicate has none yet.
      if (assignment is Debt) {
        if (await AssignmentService.isDebtInArchive(
          db,
          transactionId,
          assignment,
        )) {
          throw DomainError.invalidPayload('payload.recordId');
        }

        await _assignments.unassign(db, transactionId);
      }
    }

    await deleteDebtRecord(db, id);

    return null;
  }

  static Future<StoredDebtRecord> _find(ScopedDb db, String id) async {
    final record = await findDebtRecord(db, id);
    if (record == null) throw const DomainError(DomainErrorCode.notFound);

    // Not `notFound`: the record is there.
    if (await isOfArchivedPerson(db, id)) {
      throw DomainError.invalidPayload('payload.recordId');
    }

    return record;
  }

  static Future<void> _checkPerson(ScopedDb db, String id) async {
    if (!((await findCounterparty(db, id))?.isActive ?? false)) {
      throw const DomainError(DomainErrorCode.notFound);
    }
  }

  static Future<void> _checkAmount(ScopedDb db, Money amount) async {
    if (amount.currency.code != (await loadSettings(db)).primaryCurrency) {
      throw DomainError.invalidPayload('payload.amount');
    }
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
}
