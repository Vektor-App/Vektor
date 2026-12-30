import 'package:vektor_core/vektor_core.dart';

import '../../ledger/assignment_service.dart';
import '../../ledger/duplicate_service.dart';
import '../../store/ledger_store.dart';
import '../../store/scoped_db.dart';
import '../../store/settings_store.dart';
import '../command_handler.dart';

class ReviewHandler implements CommandHandler {
  ReviewHandler(Clock clock, RandomSource random)
    : _assignments = AssignmentService(clock, random),
      _duplicates = DuplicateService(clock, random);

  final AssignmentService _assignments;
  final DuplicateService _duplicates;

  @override
  Future<Object?> handle(ScopedDb db, Command command) => switch (command) {
    Assign() => _assign(db, command),
    Unassign() => _unassign(db, command),
    CancelWithdrawal() => _cancelWithdrawal(db, command),
    MarkEveryday() => _markEveryday(db, command),
    DismissUnrecognized() => _dismiss(db, command),
    ResolveDuplicate(:final reviewItemId, :final decision) => _done(
      _duplicates.resolve(db, reviewItemId, decision),
    ),
    Unmerge(:final transactionId) => _done(
      _duplicates.unmerge(db, transactionId),
    ),
    ResolveHold(:final transactionId, :final decision) => _done(
      _duplicates.resolveHold(db, transactionId, decision),
    ),
    _ => throw ArgumentError.value(command, 'command'),
  };

  static Future<Object?> _done(Future<void> change) => change.then((_) => null);

  Future<Object?> _assign(ScopedDb db, Assign command) async {
    final Assign(transactionId: id, :assignment, :expectStatus) = command;
    final transaction = await findTransaction(db, id);
    if (transaction == null) throw const DomainError(DomainErrorCode.notFound);

    if (expectStatus == ExpectedStatus.waiting &&
        !await AssignmentService.isEventInReview(db, id)) {
      throw const DomainError(DomainErrorCode.alreadyReviewed);
    }

    // Only `RecordDebt` and `RecordExchange` make one.
    if (assignment is Debt || assignment is Exchange) {
      throw DomainError.invalidPayload('payload.assignment');
    }

    await _checkModule(db, await findAssignment(db, id));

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

    if (!transaction.isCounted) {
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

    await _checkModule(db, old);

    if (!AssignmentService.canChange(old) ||
        await AssignmentService.isDebtInArchive(db, id, old) ||
        await AssignmentService.isExchangeInArchive(db, old)) {
      throw DomainError.invalidPayload('payload.transactionId');
    }

    await _assignments.unassign(db, id);

    return null;
  }

  /// The record of a debt would be deleted, and nobody sees it while the module
  /// is off (UC-24).
  static Future<void> _checkModule(ScopedDb db, Assignment? was) async {
    if (was is Debt && !(await loadSettings(db)).hasDebts) {
      throw DomainError.moduleDisabled(Module.debts);
    }
  }

  Future<Object?> _cancelWithdrawal(
    ScopedDb db,
    CancelWithdrawal command,
  ) async {
    final id = command.transactionId;
    final transaction = await findTransaction(db, id);
    if (transaction == null) throw const DomainError(DomainErrorCode.notFound);

    if (!transaction.isCounted) {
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

    if (transaction == null) {
      throw DomainError.invalidPayload('payload.reviewItemId');
    }

    // So does an app without transfers answer about one.
    await _assignments.assign(
      db,
      item.transactionId,
      transaction.isInTransfer ? const OwnTransfer() : const Everyday(),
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
