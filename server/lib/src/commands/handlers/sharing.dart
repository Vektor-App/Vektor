import 'package:vektor_core/vektor_core.dart';

import '../../store/pair_store.dart';
import '../../store/scoped_db.dart';
import '../../store/settings_store.dart';
import '../command_handler.dart';

/// The pairs of joint payers (UC-22). Runs under the locks of both, see
/// `CommandService`.
class SharingHandler implements CommandHandler {
  SharingHandler(this._clock, this._random);

  final Clock _clock;
  final RandomSource _random;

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
    final pair = await db.requireMember(command.pairId);

    switch (pair.status) {
      case PairStatus.broken:
        throw const DomainError(DomainErrorCode.pairBroken);
      case PairStatus.active:
        await updateDefaultShares(db, pair, command.shares);
      case PairStatus.invited || PairStatus.declined:
        throw DomainError.invalidPayload('payload.pairId');
    }

    return null;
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
