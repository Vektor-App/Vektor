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
    Unassign() => _unassign(db, command),
    CancelWithdrawal() => _cancelWithdrawal(db, command),
    MarkEveryday() => _markEveryday(db, command),
    DismissUnrecognized() => _dismiss(db, command),
    _ => throw ArgumentError.value(command, 'command'),
  };

  Future<Object?> _assign(ScopedDb db, Assign command) async {
    final Assign(transactionId: id, :assignment, :expectStatus) = command;
    final transaction = await findTransaction(db, id);
    if (transaction == null) throw const DomainError(DomainErrorCode.notFound);

    if (expectStatus == ExpectedStatus.waiting &&
        !await AssignmentService.isEventInReview(db, id)) {
      throw const DomainError(DomainErrorCode.alreadyReviewed);
    }

    // An app without transfers offers only these for one that waits.
    final isOfOldApp =
        expectStatus == ExpectedStatus.waiting &&
        (assignment is LargeOther || assignment is OtherIncome) &&
        (await findTransferOf(db, id) != null);

    await _assignments.choose(
      db,
      id,
      isOfOldApp ? const OwnTransfer() : assignment,
      otherAccountId: command.otherAccountId,
    );

    return null;
  }

  Future<Object?> _unassign(ScopedDb db, Unassign command) async {
    final Unassign(transactionId: id, :assignment) = command;
    final transaction = await findTransaction(db, id);
    if (transaction == null) throw const DomainError(DomainErrorCode.notFound);

    if (transaction.isMerged) {
      throw DomainError.invalidPayload('payload.transactionId');
    }

    final old = await findAssignment(db, id);
    // It was undone before.
    if (old == null && await AssignmentService.isEventInReview(db, id)) {
      return null;
    }

    if (!AssignmentService.isSame(
      old,
      AssignmentService.withAnswerOf(old, assignment),
    )) {
      throw const DomainError(DomainErrorCode.alreadyReviewed);
    }

    if (!AssignmentService.canChange(old)) {
      throw DomainError.invalidPayload('payload.transactionId');
    }

    await _assignments.unassign(db, id);

    return null;
  }

  Future<Object?> _cancelWithdrawal(
    ScopedDb db,
    CancelWithdrawal command,
  ) async {
    final id = command.transactionId;
    final transaction = await findTransaction(db, id);
    if (transaction == null) throw const DomainError(DomainErrorCode.notFound);

    if (transaction.isMerged) {
      throw DomainError.invalidPayload('payload.transactionId');
    }

    switch (await findAssignment(db, id)) {
      case FromGoal() || FromCushion():
        await _assignments.cancelWithdrawal(db, id);
      // It was cancelled before.
      case null when await AssignmentService.isEventInReview(db, id):
        break;
      default:
        throw const DomainError(DomainErrorCode.alreadyReviewed);
    }

    return null;
  }

  Future<Object?> _markEveryday(ScopedDb db, MarkEveryday command) async {
    final item = await findReviewItem(db, command.reviewItemId);
    if (item == null) throw const DomainError(DomainErrorCode.notFound);

    if (item.status != 'waiting') {
      throw const DomainError(DomainErrorCode.alreadyReviewed);
    }

    final transaction = await findTransaction(db, item.transactionId);

    if (transaction == null || transaction.isMerged) {
      throw DomainError.invalidPayload('payload.reviewItemId');
    }

    // So does an app without transfers answer about one.
    await _assignments.assign(
      db,
      item.transactionId,
      transaction.isJoined ? const OwnTransfer() : const Everyday(),
    );

    return null;
  }

  Future<Object?> _dismiss(ScopedDb db, DismissUnrecognized command) async {
    final id = command.reviewItemId;
    final status = await findUnrecognizedStatus(db, id);
    if (status == null) throw const DomainError(DomainErrorCode.notFound);

    if (status != 'waiting') {
      throw const DomainError(DomainErrorCode.alreadyReviewed);
    }

    await setDismissed(db, id);

    return null;
  }
}
