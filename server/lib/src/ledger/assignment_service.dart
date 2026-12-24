import 'package:vektor_core/vektor_core.dart';

import '../store/ledger_store.dart';
import '../store/period_store.dart';
import '../store/scoped_db.dart';

/// Says what a transaction was for. Everything that changes this comes through
/// here, so the history has every decision (UC-14.5).
class AssignmentService {
  AssignmentService(this._clock, this._random);

  final Clock _clock;
  final RandomSource _random;

  /// Also takes the transaction out of the "review" queue.
  Future<void> assign(
    ScopedDb db,
    String transactionId,
    Assignment assignment,
  ) => _replace(db, transactionId, assignment);

  /// It waits in the "review" queue again.
  Future<void> unassign(ScopedDb db, String transactionId) =>
      _replace(db, transactionId, null);

  /// It is not `PaymentPaid` any more. What waited in the queue before waits
  /// again, what the user had marked as everyday stays so.
  Future<void> undoPayment(ScopedDb db, String transactionId) async {
    final before = await findPreviousAssignment(db, transactionId);

    await _replace(db, transactionId, before is Everyday ? before : null);
  }

  Future<void> _replace(
    ScopedDb db,
    String transactionId,
    Assignment? assignment,
  ) async {
    final was = await findAssignment(db, transactionId);

    await setAssignment(db, transactionId, assignment);
    await insertTransactionHistory(
      db,
      id: _random.uuid(),
      transactionId: transactionId,
      at: _clock.now(),
      field: 'assignment',
      was: was?.toJson(),
      became: assignment?.toJson(),
    );

    // Not when the mark has another transaction by now.
    if (was is PaymentPaid) await deleteItemMarkOf(db, transactionId);
  }
}
