import 'package:vektor_core/vektor_core.dart';

import '../store/scoped_db.dart';
import '../store/shared_store.dart';
import 'assignment_service.dart';

/// The common ledger of two joint payers (UC-23) and the own transactions of
/// the user in it. Never touches a transaction of the other one.
class SharedLedger {
  SharedLedger(this._clock, this._random)
    : _assignments = AssignmentService(_clock, _random);

  final Clock _clock;
  final RandomSource _random;
  final AssignmentService _assignments;

  /// Writes [next], which was [was], when it can be in the ledger.
  Future<void> save(
    ScopedDb db,
    SharedEntry next, {
    required SharedEntry? was,
  }) async {
    if (!next.isDeleted) {
      if (next.shares case final shares?) {
        Shares.split(next.amount, shares, next.payer);
      }

      // Both see the sums, so neither can push them out of the range.
      final others = await sumOfLedger(db, next.pairId, without: next.id);

      if (others + next.amount.minor > maxAmountMinor) {
        throw DomainError.invalidPayload('payload.amount');
      }
    }

    await saveSharedEntry(
      db,
      next,
      was: was,
      historyId: _random.uuid(),
      at: _clock.now(),
    );
  }

  /// The transactions of deleted records are not for them any more, also when
  /// the other one has deleted them: a large one waits in the review again, else
  /// it is everyday spending.
  Future<void> settle(ScopedDb db) async {
    for (final link in await findUndoneLinks(db)) {
      if (link.isMeant) await _assignments.unassign(db, link.transactionId);

      await deleteSharedLink(db, link.recordId);
    }
  }

  /// After a command has changed transactions: a record that the user has made
  /// of one that is gone or is for something else now goes too, the others have
  /// the amount and the date of theirs. One of the other member only loses the
  /// transaction.
  Future<void> follow(ScopedDb db) async {
    for (final link in await findChangedLinks(db)) {
      final (:recordId, :transactionId, :isAuthor, :isMeant, :amount, :date) =
          link;
      final entry = (await findSharedEntry(db, recordId))!;

      if (isAuthor) {
        await save(
          db,
          isMeant
              ? _withAmount(entry, amount).copyWith(date: date)
              : entry.copyWith(isDeleted: true),
          was: entry,
        );
      }

      await (isMeant
          ? setSharedLink(db, entry, transactionId)
          : deleteSharedLink(db, recordId));
    }
  }

  /// When the parts were said as amounts, only that of the payer changes.
  static SharedEntry _withAmount(SharedEntry entry, int? minor) {
    if (minor == null) return entry;

    final amount = Money(minor, entry.amount.currency);
    final next = entry.copyWith(amount: amount);
    if (entry.shares is! AmountShares) return next;

    final (payer: _, :other) = Shares.split(
      entry.amount,
      entry.shares!,
      entry.payer,
    );
    final rest = amount - other;

    if (rest.isNegative) {
      throw const DomainError(DomainErrorCode.sharesMismatch);
    }

    final isMine = entry.payer == Payer.me;

    return next.copyWith(
      shares: AmountShares(
        own: isMine ? rest : other,
        partner: isMine ? other : rest,
      ),
    );
  }
}
