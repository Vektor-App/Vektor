import 'package:vektor_core/vektor_core.dart';

import '../ledger/assignment_service.dart';
import '../ledger/ingestor.dart';
import '../ledger/reserve_corrector.dart';
import '../ledger/shared_ledger.dart';
import '../store/debt_store.dart';
import '../store/exchange_store.dart';
import '../store/scoped_db.dart';
import 'command_handler.dart';
import 'handlers/accounts.dart';
import 'handlers/debts.dart';
import 'handlers/exchange.dart';
import 'handlers/ledger.dart';
import 'handlers/payout.dart';
import 'handlers/plan.dart';
import 'handlers/review.dart';
import 'handlers/savings.dart';
import 'handlers/scenarios.dart';
import 'handlers/sessions.dart';
import 'handlers/settings.dart';
import 'handlers/sharing.dart';
import 'handlers/templates.dart';

class HandlerRegistry {
  HandlerRegistry(Clock clock, RandomSource random)
    : this._(clock, random, LedgerHandler(clock, random));

  HandlerRegistry._(Clock clock, RandomSource random, this._statements)
    : _accounts = _Resolving(AccountsHandler(clock, random), clock, random),
      _debts = _Resolving(DebtsHandler(clock, random), clock, random),
      _exchange = _Resolving(ExchangeHandler(clock, random), clock, random),
      _ledger = _Resolving(_statements, clock, random),
      _payout = _Resolving(PayoutHandler(clock, random), clock, random),
      _plan = PlanHandler(clock, random),
      _review = _Resolving(ReviewHandler(clock, random), clock, random),
      _savings = SavingsHandler(clock, random),
      _scenarios = ScenariosHandler(clock, random),
      _sessions = SessionsHandler(clock),
      _settings = SettingsHandler(clock, random),
      _sharing = SharingHandler(clock, random),
      _shared = _Resolving(SharingHandler(clock, random), clock, random),
      _templates = TemplatesHandler(clock, random);

  final CommandHandler _accounts;
  final CommandHandler _debts;
  final CommandHandler _exchange;
  final CommandHandler _ledger;
  final CommandHandler _payout;
  final PlanHandler _plan;
  final CommandHandler _review;
  final SavingsHandler _savings;
  final ScenariosHandler _scenarios;
  final SessionsHandler _sessions;
  final SettingsHandler _settings;
  final SharingHandler _sharing;
  final _Resolving _shared;
  final TemplatesHandler _templates;
  final LedgerHandler _statements;

  Future<ImportPreview> previewImport(ScopedDb db, ImportRequest request) =>
      _statements.previewImport(db, request);

  /// What follows from a record that a joint payer has deleted, or has turned
  /// round: as after a command of the user.
  Future<void> settleShared(ScopedDb db) => _shared.resolve(db);

  CommandHandler of(Command command) => switch (command) {
    UpdateSettings() => _settings,
    TerminateSession() => _sessions,
    SaveCounterparty() ||
    ArchiveCounterparty() ||
    DeleteCounterparty() ||
    RestoreArchived(kind: ArchivedKind.counterparty) ||
    RecordDebt() ||
    EditDebtRecord() ||
    DeleteDebtRecord() => _debts,
    RecordExchange() => _exchange,
    InvitePartner() ||
    AnswerInvitation() ||
    BreakPair() ||
    SetDefaultShares() => _sharing,
    RecordSharedExpense() ||
    EditSharedExpense() ||
    DeleteSharedExpense() ||
    RecordSettlement() ||
    EditSettlement() ||
    DeleteSettlement() => _shared,
    CreateAccount() ||
    ArchiveAccount() ||
    DeleteAccount() ||
    RestoreArchived() => _accounts,
    RecordTransaction() ||
    EditTransaction() ||
    DeleteTransaction() ||
    RecordBalance() ||
    RecordNotification() ||
    ImportStatement() => _ledger,
    AddPlanItem() ||
    RevisePlanItem() ||
    DeletePlanItem() ||
    UndoPlanVersion() ||
    SetDeviation() => _plan,
    MarkPayment() ||
    ConfirmPayout() ||
    CorrectPayout() ||
    ReplacePayoutTransaction() ||
    AnswerDelayedPayout() => _payout,
    SaveTransferRule() || DeleteTransferRule() || ArchiveGoal() => _savings,
    SaveScenario() ||
    ToggleScenario() ||
    DeleteScenario() ||
    ApplyScenario() => _scenarios,
    Assign() ||
    Unassign() ||
    CancelWithdrawal() ||
    MarkEveryday() ||
    DismissUnrecognized() ||
    ResolveDuplicate() ||
    Unmerge() ||
    ResolveHold() => _review,
    SaveTemplate() ||
    DeleteTemplate() ||
    SaveNotificationSource() ||
    DeleteNotificationSource() => _templates,
  };
}

/// What these commands change can change what is unknown of a balance, what
/// closed periods have taken from the reserve, the debts, the exchanges and the
/// common ledgers.
class _Resolving implements CommandHandler {
  _Resolving(this._handler, this._clock, RandomSource random)
    : _assignments = AssignmentService(_clock, random),
      _ingestor = Ingestor(_clock, random),
      _reserve = ReserveCorrector(_clock, random),
      _sharedLedger = SharedLedger(_clock, random);

  final CommandHandler _handler;
  final Clock _clock;
  final AssignmentService _assignments;
  final Ingestor _ingestor;
  final ReserveCorrector _reserve;
  final SharedLedger _sharedLedger;

  @override
  Future<Object?> handle(ScopedDb db, Command command) async {
    final result = await _handler.handle(db, command);
    await resolve(db);

    return result;
  }

  Future<void> resolve(ScopedDb db) async {
    await _sharedLedger.settle(db);
    await _assignments.leaveExchanges(db);
    await _ingestor.resolveUnknown(db);
    await followTransactions(db);
    await followExchanges(db, at: _clock.now());
    await _sharedLedger.follow(db);
    await _reserve.correct(db);
  }
}
