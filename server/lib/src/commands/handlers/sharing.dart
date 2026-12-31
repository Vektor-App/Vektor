import 'package:vektor_core/vektor_core.dart';

import '../../engine/time_zone.dart';
import '../../ledger/assignment_service.dart';
import '../../ledger/ingestor.dart';
import '../../ledger/shared_ledger.dart';
import '../../store/account_store.dart';
import '../../store/ledger_store.dart';
import '../../store/pair_store.dart';
import '../../store/scoped_db.dart';
import '../../store/settings_store.dart';
import '../../store/shared_store.dart';
import '../../store/state_store.dart';
import '../command_handler.dart';

/// The pairs of joint payers (UC-22) and their ledgers (UC-23). Runs under the
/// locks of both, see `CommandService`.
class SharingHandler implements CommandHandler {
  SharingHandler(this._clock, this._random)
    : _assignments = AssignmentService(_clock, _random),
      _ingestor = Ingestor(_clock, _random),
      _ledger = SharedLedger(_clock, _random);

  final Clock _clock;
  final RandomSource _random;
  final AssignmentService _assignments;
  final Ingestor _ingestor;
  final SharedLedger _ledger;

  @override
  Future<Object?> handle(ScopedDb db, Command command) async {
    if (!(await loadSettings(db)).modules.contains(Module.sharedExpenses)) {
      throw DomainError.moduleDisabled(Module.sharedExpenses);
    }

    return switch (command) {
      InvitePartner(:final login) => _invite(db, login),
      AnswerInvitation() => _answer(db, command),
      BreakPair(:final pairId) => _break(db, pairId),
      SetDefaultShares() => _setShares(db, command),
      RecordSharedExpense() => _recordExpense(db, command),
      EditSharedExpense() => _editExpense(db, command),
      DeleteSharedExpense(:final expenseId) => _delete(
        db,
        expenseId,
        isSettlement: false,
      ),
      RecordSettlement() => _recordSettlement(db, command),
      EditSettlement() => _editSettlement(db, command),
      DeleteSettlement(:final settlementId) => _delete(
        db,
        settlementId,
        isSettlement: true,
      ),
      _ => throw ArgumentError.value(command, 'command'),
    };
  }

  Future<Object?> _invite(ScopedDb db, String login) async {
    final partner = await findUserByLogin(db, login);
    if (partner == null) throw const DomainError(DomainErrorCode.userNotFound);

    if (partner.id == db.userId) {
      throw DomainError.invitationRejected(InvitationRefusal.self);
    }

    final pair = await findPairWith(db, partner.id);

    switch (pair) {
      case (status: PairStatus.active, id: _, isInviter: _, partner: _):
        throw DomainError.invitationRejected(InvitationRefusal.linked);
      // Sent before, maybe by another device.
      case (status: PairStatus.invited, isInviter: true, :final id, partner: _):
        return {'pairId': id};
      case (status: PairStatus.invited, isInviter: false, id: _, partner: _):
        throw DomainError.invitationRejected(InvitationRefusal.received);
      default:
        await _commonCurrency(db, partner);
    }

    final id = pair?.id ?? _random.uuid();

    if (pair == null) {
      await insertInvitation(db, partner.id, id: id, at: _clock.now());
    } else {
      await repeatInvitation(db, pair, at: _clock.now());
    }

    return {'pairId': id};
  }

  static Future<Object?> _answer(ScopedDb db, AnswerInvitation command) async {
    final pair = await db.requireMember(command.pairId);
    if (pair.isInviter) throw const DomainError(DomainErrorCode.notFound);

    final answer = command.accept ? PairStatus.active : PairStatus.declined;
    // Another device was first with the same answer.
    if (pair.status == answer) return null;

    if (pair.status != PairStatus.invited) {
      throw const DomainError(DomainErrorCode.alreadyReviewed);
    }

    final partner = (await findPartner(db, pair.id))!;
    await setPairStatus(
      db,
      pair,
      answer,
      currency: command.accept ? await _commonCurrency(db, partner) : null,
    );

    return null;
  }

  static Future<Object?> _break(ScopedDb db, String pairId) async {
    final pair = await db.requireMember(pairId);

    switch (pair.status) {
      case PairStatus.broken:
        break;
      case PairStatus.active:
        await setPairStatus(db, pair, PairStatus.broken);
      case PairStatus.invited || PairStatus.declined:
        throw DomainError.invalidPayload('payload.pairId');
    }

    return null;
  }

  static Future<Object?> _setShares(
    ScopedDb db,
    SetDefaultShares command,
  ) async {
    final pair = await _requireActive(db, command.pairId);
    await updateDefaultShares(db, pair, command.shares);

    return null;
  }

  static Future<StoredPair> _requireActive(ScopedDb db, String pairId) async {
    final pair = await db.requireMember(pairId);

    return switch (pair.status) {
      PairStatus.active => pair,
      PairStatus.broken => throw const DomainError(DomainErrorCode.pairBroken),
      PairStatus.invited ||
      PairStatus.declined => throw DomainError.invalidPayload('payload.pairId'),
    };
  }

  Future<Object?> _recordExpense(
    ScopedDb db,
    RecordSharedExpense command,
  ) async {
    final id = _random.uuid();
    final transactionId = await _record(
      db,
      SharedEntry(
        id: id,
        pairId: command.pairId,
        amount: command.amount,
        date: command.date,
        payer: command.payer,
        shares: command.shares,
        whatFor: _textOf(command.whatFor),
      ),
      Shared(id),
      transactionId: command.transactionId,
      accountId: command.accountId,
      expectStatus: command.expectStatus,
    );

    return {'expenseId': id, 'transactionId': ?transactionId};
  }

  Future<Object?> _recordSettlement(
    ScopedDb db,
    RecordSettlement command,
  ) async {
    final id = _random.uuid();
    final transactionId = await _record(
      db,
      SharedEntry(
        id: id,
        pairId: command.pairId,
        amount: command.amount,
        date: command.date,
        payer: command.payer,
        shares: null,
      ),
      Settlement(id),
      transactionId: command.transactionId,
      accountId: command.accountId,
      expectStatus: command.expectStatus,
    );

    return {'settlementId': id, 'transactionId': ?transactionId};
  }

  /// Returns the transaction whose money it is: that says so then. Only for the
  /// user, the other one sees the [entry].
  Future<String?> _record(
    ScopedDb db,
    SharedEntry entry,
    Assignment purpose, {
    required String? transactionId,
    required String? accountId,
    required ExpectedStatus? expectStatus,
  }) async {
    await _requireActive(db, entry.pairId);
    await _checkCurrency(db, entry.amount);
    final zone = await _checkDate(db, entry.date);

    if (transactionId != null) {
      await _checkTransaction(db, entry, transactionId, expectStatus);
    }

    if (accountId != null) await _checkAccount(db, accountId);

    await _ledger.save(db, entry, was: null);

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
              amount: entry.payer == Payer.me
                  ? Money(-entry.amount.minor, entry.amount.currency)
                  : entry.amount,
              occurredAt: zone.dateOf(now) == entry.date
                  ? now
                  : zone.startOf(entry.date).add(const Duration(hours: 12)),
              source: BalanceSource.manual,
              purpose: (assignment: purpose, otherAccountId: null),
            ),
          );
    final own = entered ?? transactionId;
    // Also when it waits as a possible duplicate.
    if (own != null) await setSharedLink(db, entry, own, isAuthor: true);

    return own;
  }

  /// The user has seen the same transaction, and the money goes the same way.
  static Future<void> _checkTransaction(
    ScopedDb db,
    SharedEntry entry,
    String id,
    ExpectedStatus? expectStatus,
  ) async {
    final transaction = await findTransaction(db, id);
    if (transaction == null) throw const DomainError(DomainErrorCode.notFound);

    if (expectStatus == ExpectedStatus.waiting &&
        !await AssignmentService.isEventInReview(db, id)) {
      throw const DomainError(DomainErrorCode.alreadyReviewed);
    }

    if (transaction.amount < 0 != (entry.payer == Payer.me)) {
      throw DomainError.invalidPayload('payload.payer');
    }

    if (transaction.amount.abs() != entry.amount.minor) {
      throw DomainError.invalidPayload('payload.amount');
    }

    if (transaction.occurredOn != entry.date) {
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

  Future<Object?> _editExpense(ScopedDb db, EditSharedExpense command) => _edit(
    db,
    command.expenseId,
    isSettlement: false,
    amount: command.amount,
    date: command.date,
    (was) => was.copyWith(
      amount: command.amount,
      date: command.date,
      payer: command.payer,
      shares: command.shares,
      whatFor: command.whatFor?.trim(),
    ),
  );

  Future<Object?> _editSettlement(ScopedDb db, EditSettlement command) => _edit(
    db,
    command.settlementId,
    isSettlement: true,
    amount: command.amount,
    date: command.date,
    (was) => was.copyWith(
      amount: command.amount,
      date: command.date,
      payer: command.payer,
    ),
  );

  Future<Object?> _edit(
    ScopedDb db,
    String id,
    SharedEntry Function(SharedEntry was) change, {
    required bool isSettlement,
    required Money? amount,
    required LocalDate? date,
  }) async {
    final was = await _find(db, id, isSettlement: isSettlement);
    // The other one may have deleted it just now.
    if (was.isDeleted) throw const DomainError(DomainErrorCode.notFound);

    await _requireActive(db, was.pairId);
    if (amount != null) await _checkCurrency(db, amount);
    if (date != null) await _checkDate(db, date);

    await _ledger.save(db, change(was), was: was);

    return null;
  }

  /// It stays in the ledger, marked. Its transaction is settled after it, see
  /// [SharedLedger.settle].
  Future<Object?> _delete(
    ScopedDb db,
    String id, {
    required bool isSettlement,
  }) async {
    final was = await _find(db, id, isSettlement: isSettlement);
    await _requireActive(db, was.pairId);
    await _ledger.save(db, was.copyWith(isDeleted: true), was: was);

    return null;
  }

  static Future<SharedEntry> _find(
    ScopedDb db,
    String id, {
    required bool isSettlement,
  }) async {
    final entry = await findSharedEntry(db, id);

    return entry == null || entry.isSettlement != isSettlement
        ? throw const DomainError(DomainErrorCode.notFound)
        : entry;
  }

  static String? _textOf(String? whatFor) => switch (whatFor?.trim()) {
    null || '' => null,
    final text => text,
  };

  static Future<void> _checkCurrency(ScopedDb db, Money amount) async {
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

  /// The primary currency of both.
  static Future<String> _commonCurrency(ScopedDb db, OtherUser partner) async {
    final currency = (await loadSettings(db)).primaryCurrency;

    if (currency == null || currency != partner.primaryCurrency) {
      throw DomainError.invitationRejected(InvitationRefusal.currency);
    }

    return currency;
  }
}
