import '../assignment/assignment.dart';
import '../money/currency.dart';
import '../money/money.dart';
import '../plan/payment_mark.dart';
import '../plan/plan_item_data.dart';
import '../time/local_date.dart';
import 'command_id.dart';

sealed class Command {
  const Command(this.id);

  final CommandId id;

  /// Whether the client may keep the command and send it later.
  bool get offlineCapable => false;
}

enum Language { ru, en }

enum Module { debts, secondCurrency, sharedExpenses, scenarios }

/// The step at which an interrupted setup goes on (UC-2).
enum SetupStep {
  language,
  modules,
  accounts,
  threshold,
  income,
  notifications,
  done,
}

/// From these amounts a transaction is large. Without [second] the threshold of
/// the second currency does not change.
class Thresholds {
  const Thresholds({required this.primary, this.second});

  final Money primary;
  final Money? second;
}

/// A null field does not change.
class UpdateSettings extends Command {
  const UpdateSettings(
    super.id, {
    this.language,
    this.timeZone,
    this.primaryCurrency,
    this.secondCurrency,
    this.thresholds,
    this.modules,
    this.setupStep,
  });

  final Language? language;

  /// IANA name. The codec does not know the list of zones.
  final String? timeZone;
  final Currency? primaryCurrency;
  final Currency? secondCurrency;
  final Thresholds? thresholds;

  /// All modules that are on.
  final Set<Module>? modules;
  final SetupStep? setupStep;
}

enum AccountType { everyday, savings }

enum CurrencyRole { primary, second }

class CreateAccount extends Command {
  const CreateAccount(
    super.id, {
    required this.name,
    required this.type,
    required this.currencyRole,
    required this.balance,
  });

  final String name;
  final AccountType type;
  final CurrencyRole currencyRole;
  final Money balance;
}

class DeleteAccount extends Command {
  const DeleteAccount(super.id, {required this.accountId});

  final String accountId;
}

/// What the user chose for a transaction entered by hand.
enum EntryIntent { everyday, review }

/// The assignment of the entry comes with the transfers.
class RecordTransaction extends Command {
  const RecordTransaction(
    super.id, {
    required this.accountId,
    required this.amount,
    required this.occurredAt,
    required this.intent,
    this.replacesReviewItemId,
  });

  final String accountId;

  /// Negative for an expense.
  final Money amount;
  final DateTime occurredAt;
  final EntryIntent intent;

  /// An unrecognized notification that is entered by hand instead.
  final String? replacesReviewItemId;

  @override
  bool get offlineCapable => true;
}

/// What the clocks of the user show.
typedef ClockTime = ({int hour, int minute});

/// Corrects a transaction (UC-25). A null field does not change. [date] and
/// [time] are in the time zone of the user.
class EditTransaction extends Command {
  const EditTransaction(
    super.id, {
    required this.transactionId,
    this.amount,
    this.date,
    this.time,
    this.accountId,
  });

  final String transactionId;

  /// Negative for an expense.
  final Money? amount;
  final LocalDate? date;
  final ClockTime? time;
  final String? accountId;
}

class DeleteTransaction extends Command {
  const DeleteTransaction(super.id, {required this.transactionId});

  final String transactionId;
}

enum BalanceKind { available, posted }

/// The balance of an account that the user sees in the bank.
class RecordBalance extends Command {
  const RecordBalance(
    super.id, {
    required this.accountId,
    required this.amount,
    required this.kind,
    required this.at,
  });

  final String accountId;
  final Money amount;
  final BalanceKind kind;

  /// The moment of the entry.
  final DateTime at;

  @override
  bool get offlineCapable => true;
}

/// Creates a plan item with its first version (UC-10).
class AddPlanItem extends Command {
  const AddPlanItem(
    super.id, {
    required this.data,
    required this.effectiveFrom,
    this.reason,
  });

  final PlanItemData data;
  final LocalDate effectiveFrom;
  final String? reason;
}

class RevisePlanItem extends Command {
  const RevisePlanItem(
    super.id, {
    required this.itemId,
    required this.data,
    required this.effectiveFrom,
    required this.reason,
  });

  final String itemId;

  /// Of the same kind as before.
  final PlanItemData data;
  final LocalDate effectiveFrom;
  final String reason;
}

class DeletePlanItem extends Command {
  const DeletePlanItem(
    super.id, {
    required this.itemId,
    required this.effectiveFrom,
    required this.reason,
  });

  final String itemId;
  final LocalDate effectiveFrom;
  final String reason;
}

/// Cancels [versionId], the last version of the item that is not cancelled yet.
class UndoPlanVersion extends Command {
  const UndoPlanVersion(
    super.id, {
    required this.itemId,
    required this.versionId,
  });

  final String itemId;
  final String versionId;
}

/// Says what happened to a mandatory payment of one date (UC-4).
class MarkPayment extends Command {
  const MarkPayment(
    super.id, {
    required this.itemId,
    required this.occurrence,
    required this.mark,
    this.transactionId,
  });

  final String itemId;
  final LocalDate occurrence;
  final PaymentMark mark;

  /// What it was paid with. Only of a paid one.
  final String? transactionId;
}

/// What the transaction must be in the "review" queue for a command to apply.
enum ExpectedStatus { waiting }

/// Says what a transaction was for (UC-14).
class Assign extends Command {
  const Assign(
    super.id, {
    required this.transactionId,
    required this.assignment,
    this.expectStatus,
  });

  final String transactionId;
  final Assignment assignment;

  /// From the queue: a second decision about the same item is not applied. Null
  /// changes the assignment whatever it was.
  final ExpectedStatus? expectStatus;
}

/// Undoes a decision of the review: the transaction waits there again.
class Unassign extends Command {
  const Unassign(
    super.id, {
    required this.transactionId,
    required this.assignment,
  });

  final String transactionId;

  /// The one that the user undoes. Another one by now stays.
  final Assignment assignment;
}

/// Takes a large transaction or a difference out of the "review" queue.
class MarkEveryday extends Command {
  const MarkEveryday(super.id, {required this.reviewItemId});

  final String reviewItemId;
}

class TerminateSession extends Command {
  const TerminateSession(super.id, {required this.sessionId});

  final String sessionId;
}
