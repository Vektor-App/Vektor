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
      InvitePartner() => _invite(db, command),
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

  Future<Object?> _invite(ScopedDb db, InvitePartner command) async {
    final settings = await loadSettings(db);
    final asked = command.currency?.code;

    if (asked != null) {
      if (asked != settings.primaryCurrency &&
          asked != settings.secondCurrency) {
        throw DomainError.invalidPayload('payload.currency');
      }

      AssignmentService.checkLedger(settings, asked);
    }

    final partner = await findUserByLogin(db, command.login);
    if (partner == null) throw const DomainError(DomainErrorCode.userNotFound);

    if (partner.id == db.userId) {
      throw DomainError.invitationRejected(InvitationRefusal.self);
    }

    final pair = await findPairWith(db, partner.id);

    if (pair?.status == PairStatus.active) {
      throw DomainError.invitationRejected(InvitationRefusal.linked);
    }

    final isWaiting = pair?.status == PairStatus.invited;

    if (isWaiting && !pair!.isInviter) {
      throw DomainError.invitationRejected(InvitationRefusal.received);
    }

    // Sent before, maybe by another device.
    if (isWaiting && (asked == null || asked == pair!.currency)) {
      return {'pairId': pair!.id};
    }

    final currency = asked ?? settings.primaryCurrency;

    if (currency == null || !partner.currencies.contains(currency)) {
      throw DomainError.invitationRejected(InvitationRefusal.currency);
    }

    final id = pair?.id ?? _random.uuid();
    final now = _clock.now();

    if (pair == null) {
      await insertInvitation(
        db,
        partner.id,
        id: id,
        currency: currency,
        at: now,
      );
    } else if (isWaiting) {
      await setPairStatus(db, pair, pair.status, currency: currency);
    } else {
      await repeatInvitation(db, pair, currency: currency, at: now);
    }

    return {'pairId': id};
  }

  static Future<Object?> _answer(ScopedDb db, AnswerInvitation command) async {
    final pair = await db.requireMember(command.pairId);
    if (pair.isInviter) throw const DomainError(DomainErrorCode.notFound);

    final seen = command.currency;

    // Before everything else: an acceptance of another one is no success.
    if (seen != null && seen.code != pair.currency) {
      throw DomainError.invitationRejected(InvitationRefusal.changed);
    }

    final answer = command.accept ? PairStatus.active : PairStatus.declined;
    // Another device was first with the same answer.
    if (pair.status == answer) return null;

    if (pair.status != PairStatus.invited) {
      throw const DomainError(DomainErrorCode.alreadyReviewed);
    }

    if (command.accept) await _checkBoth(db, pair, isSeen: seen != null);

    await setPairStatus(db, pair, answer, currency: pair.currency);

    return null;
  }

  /// Both have the currency of the ledger. An app that has not shown it
  /// ([isSeen]) shows every ledger in the primary one.
  static Future<void> _checkBoth(
    ScopedDb db,
    StoredPair pair, {
    required bool isSeen,
  }) async {
    final settings = await loadSettings(db);

    if (pair.currency != settings.primaryCurrency &&
        !(isSeen && pair.currency == settings.secondCurrency)) {
      throw DomainError.invitationRejected(InvitationRefusal.currency);
    }

    final inviter = (await findPartner(db, pair.id))!;

    if (!inviter.currencies.contains(pair.currency)) {
      throw DomainError.invitationRejected(InvitationRefusal.inviterCurrency);
    }

    AssignmentService.checkLedger(settings, pair.currency);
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

    switch (pair.status) {
      case PairStatus.active:
        AssignmentService.checkLedger(await loadSettings(db), pair.currency);

        return pair;
      case PairStatus.broken:
        throw const DomainError(DomainErrorCode.pairBroken);
      case PairStatus.invited || PairStatus.declined:
        throw DomainError.invalidPayload('payload.pairId');
    }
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
      isOtherCurrency: command.isOtherCurrency ?? false,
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
      isOtherCurrency: command.isOtherCurrency ?? false,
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
    required bool isOtherCurrency,
  }) async {
    final pair = await _requireActive(db, entry.pairId);
    _checkCurrency(pair, entry.amount);
    final zone = await _checkDate(db, entry.date);

    if (transactionId != null) {
      await _checkTransaction(db, entry, transactionId, expectStatus);
    }

    final role = accountId == null
        ? null
        : await _checkAccount(db, accountId, entry.amount.currency);

    await _ledger.save(db, entry, was: null);
    if (isOtherCurrency) await setOtherCurrency(db, entry, isOther: true);

    if (transactionId != null) {
      await _assignments.choose(db, transactionId, purpose);
    }

    final now = _clock.now();
    final entered = accountId == null || role == null
        ? null
        : await _ingestor.recordTransaction(
            db,
            Incoming(
              accountId: accountId,
              currencyRole: role,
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

    if (!await AssignmentService.isIn(
      db,
      transaction.accountId,
      entry.amount.currency,
    )) {
      throw DomainError.invalidPayload('payload.transactionId');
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

  /// Returns which of the currencies of the user it is in.
  static Future<CurrencyRole> _checkAccount(
    ScopedDb db,
    String id,
    Currency currency,
  ) async {
    final account = await findAccount(db, id);

    if (account == null || !account.isActive) {
      throw const DomainError(DomainErrorCode.notFound);
    }

    if (!await AssignmentService.isIn(db, id, currency)) {
      throw DomainError.invalidPayload('payload.accountId');
    }

    return CurrencyRole.values.byName(account.currencyRole);
  }

  Future<Object?> _editExpense(ScopedDb db, EditSharedExpense command) => _edit(
    db,
    command.expenseId,
    isSettlement: false,
    amount: command.amount,
    date: command.date,
    isOtherCurrency: command.isOtherCurrency,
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
    isOtherCurrency: command.isOtherCurrency,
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
    required bool? isOtherCurrency,
  }) async {
    final was = await _find(db, id, isSettlement: isSettlement);
    // The other one may have deleted it just now.
    if (was.isDeleted) throw const DomainError(DomainErrorCode.notFound);

    final pair = await _requireActive(db, was.pairId);
    if (amount != null) _checkCurrency(pair, amount);
    if (date != null) await _checkDate(db, date);

    final next = change(was);

    // The money of the other one, or of a transaction: its account is known.
    if ((isOtherCurrency ?? false) &&
        (!next.isSettlement && next.payer == Payer.partner ||
            (await findSharedLink(db, id))?.transactionId != null)) {
      throw DomainError.invalidPayload('payload.isOtherCurrency');
    }

    await _ledger.save(db, next, was: was);

    if (isOtherCurrency != null) {
      await setOtherCurrency(db, next, isOther: isOtherCurrency);
    }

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

  static void _checkCurrency(StoredPair pair, Money amount) {
    if (amount.currency.code != pair.currency) {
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
