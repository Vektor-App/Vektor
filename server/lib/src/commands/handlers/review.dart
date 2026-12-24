import 'package:vektor_core/vektor_core.dart';

import '../../ledger/assignment_service.dart';
import '../../store/ledger_store.dart';
import '../../store/scoped_db.dart';
import '../command_handler.dart';

class ReviewHandler implements CommandHandler {
  ReviewHandler(Clock clock, RandomSource random)
    : _assignments = AssignmentService(clock, random);

  final AssignmentService _assignments;

  @override
  Future<Object?> handle(ScopedDb db, Command command) => switch (command) {
    Assign() => _assign(db, command),
    MarkEveryday() => _markEveryday(db, command),
    _ => throw ArgumentError.value(command, 'command'),
  };

  Future<Object?> _assign(ScopedDb db, Assign command) async {
    final Assign(transactionId: id, :assignment, :expectStatus) = command;
    final transaction = await findTransaction(db, id);
    if (transaction == null) throw const DomainError(DomainErrorCode.notFound);

    if (expectStatus == ExpectedStatus.waiting && !await isInReview(db, id)) {
      throw const DomainError(DomainErrorCode.alreadyReviewed);
    }

    final old = switch (transaction.assignment) {
      null => null,
      final json => Assignment.fromJson(json),
    };

    // The other ones have records of their own.
    final canChange = switch (old) {
      null ||
      Everyday() ||
      LargeOther() ||
      OtherIncome() ||
      PaymentPaid() => true,
      _ => false,
    };

    if (transaction.isJoined || !canChange) {
      throw DomainError.invalidPayload('payload.transactionId');
    }

    final isMeant = switch (assignment) {
      LargeOther() => transaction.amount < 0,
      OtherIncome() => transaction.amount > 0,
      _ => false,
    };
    if (!isMeant) throw DomainError.invalidPayload('payload.assignment');

    // Neither of the two has fields.
    if (old?.runtimeType == assignment.runtimeType) return null;

    await _assignments.assign(db, id, assignment);

    return null;
  }

  Future<Object?> _markEveryday(ScopedDb db, MarkEveryday command) async {
    final item = await findReviewItem(db, command.reviewItemId);
    if (item == null) throw const DomainError(DomainErrorCode.notFound);

    if (item.status != 'waiting') {
      throw const DomainError(DomainErrorCode.alreadyReviewed);
    }

    await _assignments.assign(db, item.transactionId, const Everyday());

    return null;
  }
}
