import 'package:vektor_core/vektor_core.dart';

import 'command_handler.dart';
import 'handlers/accounts.dart';
import 'handlers/ledger.dart';
import 'handlers/payout.dart';
import 'handlers/plan.dart';
import 'handlers/review.dart';
import 'handlers/savings.dart';
import 'handlers/sessions.dart';
import 'handlers/settings.dart';

class HandlerRegistry {
  HandlerRegistry(Clock clock, RandomSource random)
    : _accounts = AccountsHandler(clock, random),
      _ledger = LedgerHandler(clock, random),
      _payout = PayoutHandler(clock, random),
      _plan = PlanHandler(clock, random),
      _review = ReviewHandler(clock, random),
      _savings = SavingsHandler(clock, random),
      _sessions = SessionsHandler(clock),
      _settings = SettingsHandler(clock, random);

  final AccountsHandler _accounts;
  final LedgerHandler _ledger;
  final PayoutHandler _payout;
  final PlanHandler _plan;
  final ReviewHandler _review;
  final SavingsHandler _savings;
  final SessionsHandler _sessions;
  final SettingsHandler _settings;

  CommandHandler of(Command command) => switch (command) {
    UpdateSettings() => _settings,
    TerminateSession() => _sessions,
    CreateAccount() || DeleteAccount() => _accounts,
    RecordTransaction() ||
    EditTransaction() ||
    DeleteTransaction() ||
    RecordBalance() => _ledger,
    AddPlanItem() ||
    RevisePlanItem() ||
    DeletePlanItem() ||
    UndoPlanVersion() => _plan,
    MarkPayment() => _payout,
    SaveTransferRule() || DeleteTransferRule() || ArchiveGoal() => _savings,
    Assign() || Unassign() || MarkEveryday() => _review,
    // Until its handler (phase 44), like any unknown type.
    SaveTemplate() => throw DomainError.invalidPayload('type'),
  };
}
