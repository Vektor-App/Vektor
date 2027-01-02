import '../assignment/assignment.dart';
import '../money/currency.dart';
import '../money/money.dart';
import '../plan/closing_mark.dart';
import '../plan/deviation_change.dart';
import '../plan/item_ref.dart';
import '../plan/payment_mark.dart';
import '../plan/plan_item_data.dart';
import '../plan/scenario_change.dart';
import '../sharing/share_spec.dart';
import '../sharing/shares.dart';
import '../template/template.dart';
import '../time/local_date.dart';
import 'command_id.dart';
import 'import_request.dart';
import 'move_to.dart';
import 'parsed_notification.dart';

sealed class Command {
  const Command(this.id);

  final CommandId id;

  /// Whether the client may keep the command and send it later.
  bool get offlineCapable => false;
}

enum Language { ru, en, uk }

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
    this.module,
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

  /// Turns one of them on or off, the others stay as they are now: another
  /// device can have changed them. Not together with [modules].
  final ({Module module, bool isOn})? module;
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

/// Takes the account out of every calculation, its history stays (UC-25).
class ArchiveAccount extends Command {
  const ArchiveAccount(
    super.id, {
    required this.accountId,
    required this.balanceConfirmed,
  });

  final String accountId;

  /// The user knows that its balance is not counted any more.
  final bool balanceConfirmed;
}

class DeleteAccount extends Command {
  const DeleteAccount(super.id, {required this.accountId});

  final String accountId;
}

enum ArchivedKind { account, goal, counterparty }

/// Out of the archive: it counts again. A goal comes back without the money that
/// was moved out of it (UC-25).
class RestoreArchived extends Command {
  const RestoreArchived(
    super.id, {
    required this.kind,
    required this.archivedId,
    this.accountId,
  });

  final ArchivedKind kind;

  /// `id` in the payload.
  final String archivedId;

  /// Where the savings of a goal are from now on. It is needed when its account
  /// was archived or deleted meanwhile.
  final String? accountId;
}

/// What the user chose for a transaction entered by hand.
enum EntryIntent { everyday, review }

class RecordTransaction extends Command {
  const RecordTransaction(
    super.id, {
    required this.accountId,
    required this.amount,
    required this.occurredAt,
    required this.intent,
    this.replacesReviewItemId,
    this.assignment,
    this.otherAccountId,
  });

  final String accountId;

  /// Negative for an expense.
  final Money amount;
  final DateTime occurredAt;
  final EntryIntent intent;

  /// An unrecognized notification that is entered by hand instead.
  final String? replacesReviewItemId;

  /// What it was for, recorded together with it. The server has to check it.
  final Assignment? assignment;

  /// As in [Assign].
  final String? otherAccountId;

  @override
  bool get offlineCapable => assignment == null;
}

/// What the clocks of the user show.
typedef ClockTime = ({int hour, int minute});

/// Corrects a transaction (UC-25). A null field does not change. [date] and
/// [time] are in the time zone of the user.
class EditTransaction extends Command {
  const EditTransaction(
    super.id, {
    required this.transactionId,
    this.otherSideId,
    this.amount,
    this.date,
    this.time,
    this.accountId,
    this.otherAmount,
    this.otherAccountId,
    this.reason,
  });

  final String transactionId;

  /// The other side of the transfer or the exchange that the user has seen: the
  /// amount and the day of it change too.
  final String? otherSideId;

  /// Negative for an expense.
  final Money? amount;
  final LocalDate? date;
  final ClockTime? time;
  final String? accountId;

  /// Of the other side of an exchange, in its currency and with its sign: both
  /// amounts are needed, also when they stay.
  final Money? otherAmount;

  /// Only of an exchange, like [otherAmount].
  final String? otherAccountId;

  /// Needed for another amount of a payout.
  final String? reason;
}

class DeleteTransaction extends Command {
  const DeleteTransaction(
    super.id, {
    required this.transactionId,
    this.otherSideId,
  });

  final String transactionId;

  /// The other side of the transfer or the exchange that the user has seen: it
  /// is deleted too.
  final String? otherSideId;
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

/// A notification of an app that the user has chosen on this phone (UC-12). Its
/// text stays there. The server takes the phone from the session.
class RecordNotification extends Command {
  const RecordNotification(
    super.id, {
    required this.sourceRef,
    required this.notificationKey,
    required this.package,
    required this.postedAt,
    this.parsed,
  });

  /// The id of the original on the phone: that is recorded once.
  final String sourceRef;

  /// SHA-256 of its Android key, in hex.
  final String notificationKey;
  final String package;
  final DateTime postedAt;

  /// Null when it was not recognized.
  final ParsedNotification? parsed;

  @override
  bool get offlineCapable => true;
}

/// Records the lines and the balance of a statement (UC-16).
class ImportStatement extends Command {
  const ImportStatement(super.id, this.request);

  final ImportRequest request;
}

/// Creates a plan item with its first version (UC-10).
class AddPlanItem extends Command {
  const AddPlanItem(
    super.id, {
    required this.data,
    required this.effectiveFrom,
    this.reason,
    this.opening,
  });

  final PlanItemData data;
  final LocalDate effectiveFrom;
  final String? reason;

  /// What is set aside already for a goal or the cushion, above 0.
  final Money? opening;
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
    this.moveTo,
  });

  final String itemId;
  final LocalDate effectiveFrom;
  final String reason;

  /// Only of a goal; one with money needs it.
  final MoveTo? moveTo;
}

/// Takes a goal out of the plan, it can be restored without its money (UC-25).
class ArchiveGoal extends Command {
  const ArchiveGoal(super.id, {required this.goalId, this.moveTo});

  final String goalId;

  /// A goal with money needs it.
  final MoveTo? moveTo;
}

/// "A transfer of [amount] to an account goes to [target]" (UC-6.5).
class SaveTransferRule extends Command {
  const SaveTransferRule(
    super.id, {
    this.ruleId,
    required this.toAccountId,
    this.fromAccountId,
    required this.amount,
    required this.target,
  });

  /// Null for a new one.
  final String? ruleId;
  final String toAccountId;

  /// Null for a transfer from any account.
  final String? fromAccountId;
  final Money amount;
  final SavingsTarget target;
}

class DeleteTransferRule extends Command {
  const DeleteTransferRule(super.id, {required this.ruleId});

  final String ruleId;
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

/// Changes one plan item in the open period only, without a version (UC-10.5).
class SetDeviation extends Command {
  const SetDeviation(
    super.id, {
    required this.periodId,
    required this.item,
    required this.change,
    this.reason,
  });

  /// The one that was open for the user: another device may have closed it.
  final String periodId;
  final ItemRef item;
  final DeviationChange change;
  final String? reason;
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

/// Closes the open period and opens the next one, or the first after the initial
/// one (UC-9). Repeated, also with other content, it changes nothing: the payout
/// of [expectedDate] is confirmed once.
class ConfirmPayout extends Command {
  const ConfirmPayout(
    super.id, {
    required this.expectedDate,
    required this.amount,
    required this.actualDate,
    this.transactionId,
    this.noPayout = false,
    required this.closingMarks,
    this.deviations = const [],
    this.surplusTo,
  });

  /// The date by which the payout is known.
  final LocalDate expectedDate;
  final Money amount;

  /// The first day of the new period.
  final LocalDate actualDate;

  /// The inflow, when it is recorded.
  final String? transactionId;

  /// There will be none: the amount is 0, the period opens on [expectedDate].
  final bool noPayout;

  /// An open item without one stays in the closed period as not marked.
  final List<ClosingMark> closingMarks;

  /// Of the period that the payout opens.
  final List<(ItemRef, DeviationChange)> deviations;

  /// Where what is not allocated goes, or a part of it.
  final Split? surplusTo;
}

/// Another amount of the payout that opened the period, 0 when it has not come
/// (UC-9). The allocation stays.
class CorrectPayout extends Command {
  const CorrectPayout(
    super.id, {
    required this.payoutId,
    required this.amount,
    required this.reason,
  });

  final String payoutId;
  final Money amount;
  final String reason;
}

/// The payout that opened the period came with another inflow, and has its
/// amount.
class ReplacePayoutTransaction extends Command {
  const ReplacePayoutTransaction(
    super.id, {
    required this.payoutId,
    required this.transactionId,
    this.reason,
  });

  final String payoutId;
  final String transactionId;

  /// Required for another amount.
  final String? reason;
}

/// The answer to "is this the delayed payout?" after "no payout".
class AnswerDelayedPayout extends Command {
  const AnswerDelayedPayout(
    super.id, {
    required this.transactionId,
    required this.isPayout,
  });

  final String transactionId;

  /// False: it is other income.
  final bool isPayout;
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
    this.otherAccountId,
  });

  final String transactionId;
  final Assignment assignment;

  /// From the queue: a second decision about the same item is not applied. Null
  /// changes the assignment whatever it was.
  final ExpectedStatus? expectStatus;

  /// The other account of an own transfer with one visible side.
  final String? otherAccountId;
}

/// Undoes what a transaction was for. One that is large, or was decided in the
/// review, waits there again.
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

/// Puts back what was taken out of a goal or the cushion. The transaction waits
/// in the "review" queue again (UC-11).
class CancelWithdrawal extends Command {
  const CancelWithdrawal(super.id, {required this.transactionId});

  final String transactionId;
}

/// Takes a large transaction or a difference out of the "review" queue.
class MarkEveryday extends Command {
  const MarkEveryday(super.id, {required this.reviewItemId});

  final String reviewItemId;
}

/// Takes an unrecognized notification out of the "review" queue: it was not a
/// transaction.
class DismissUnrecognized extends Command {
  const DismissUnrecognized(super.id, {required this.reviewItemId});

  final String reviewItemId;
}

enum DuplicateDecision { merge, different }

/// Says whether the two transactions of an item in the "review" queue are one
/// (UC-18).
class ResolveDuplicate extends Command {
  const ResolveDuplicate(
    super.id, {
    required this.reviewItemId,
    required this.decision,
  });

  final String reviewItemId;
  final DuplicateDecision decision;
}

/// Takes a transaction out of the one it was merged into: they are different.
class Unmerge extends Command {
  const Unmerge(super.id, {required this.transactionId});

  final String transactionId;
}

enum HoldDecision { cancelled, keep }

/// Says what became of a hold without a posting.
class ResolveHold extends Command {
  const ResolveHold(
    super.id, {
    required this.transactionId,
    required this.decision,
  });

  final String transactionId;
  final HoldDecision decision;
}

/// A person outside the app (UC-20). Without [counterpartyId] a new one.
class SaveCounterparty extends Command {
  const SaveCounterparty(super.id, {this.counterpartyId, required this.name});

  final String? counterpartyId;
  final String name;
}

/// Takes the person and the debts out of every calculation, the records stay.
class ArchiveCounterparty extends Command {
  const ArchiveCounterparty(super.id, {required this.counterpartyId});

  final String counterpartyId;
}

/// Only one without debt records.
class DeleteCounterparty extends Command {
  const DeleteCounterparty(super.id, {required this.counterpartyId});

  final String counterpartyId;
}

enum DebtKind {
  lent,
  borrowed,

  /// A repayment to the user.
  returnedToMe,

  /// A repayment of the user.
  returnedByMe;

  /// Whether the money goes from the user to the person: then the person owes
  /// more, or the user less.
  bool get isGiven => this == lent || this == returnedByMe;

  bool get isRepayment => this == returnedToMe || this == returnedByMe;
}

/// With [transactionId] it is what this transaction was for, with [accountId] a
/// new transaction is recorded too. With neither it was cash or before the app:
/// no balance changes.
class RecordDebt extends Command {
  const RecordDebt(
    super.id, {
    required this.counterpartyId,
    required this.kind,
    required this.amount,
    required this.date,
    this.expectedDate,
    this.transactionId,
    this.accountId,
    this.expectStatus,
  });

  final String counterpartyId;
  final DebtKind kind;

  /// Always positive. That of [transactionId], like [date].
  final Money amount;
  final LocalDate date;

  /// When the rest of it is expected back.
  final LocalDate? expectedDate;
  final String? transactionId;
  final String? accountId;

  /// As in [Assign], only with [transactionId].
  final ExpectedStatus? expectStatus;
}

/// The whole new content of the record: without [expectedDate] it has none.
class EditDebtRecord extends Command {
  const EditDebtRecord(
    super.id, {
    required this.recordId,
    required this.counterpartyId,
    required this.kind,
    this.amount,
    this.date,
    this.expectedDate,
  });

  final String recordId;
  final String counterpartyId;
  final DebtKind kind;

  /// Null, like [date], for a record with a transaction: those are changed
  /// there.
  final Money? amount;
  final LocalDate? date;
  final LocalDate? expectedDate;
}

/// Its transaction stays, without a purpose.
class DeleteDebtRecord extends Command {
  const DeleteDebtRecord(super.id, {required this.recordId});

  final String recordId;
}

/// One side of an exchange. Without [transactionId] a new transaction is
/// recorded.
class ExchangeSide {
  const ExchangeSide({
    required this.accountId,
    this.amount,
    this.transactionId,
  });

  final String accountId;

  /// Always positive. That of [transactionId]. Both sides need theirs, the server
  /// says so.
  final Money? amount;
  final String? transactionId;
}

/// Money of one of the two currencies for money of the other one (UC-21). The
/// rate is the pair of the amounts.
class RecordExchange extends Command {
  const RecordExchange(
    super.id, {
    required this.from,
    required this.to,
    required this.date,
    this.expectStatus,
  });

  final ExchangeSide from;
  final ExchangeSide to;

  /// That of the transaction, of two the one in the primary currency.
  final LocalDate date;

  /// As in [Assign], of the only transaction or of any of the two.
  final ExpectedStatus? expectStatus;
}

/// Asks another user of the server to keep shared expenses together (UC-22).
class InvitePartner extends Command {
  const InvitePartner(super.id, {required this.login, this.currency});

  final String login;

  /// That of the ledger. Null from an app that does not ask: the primary one of
  /// the user.
  final Currency? currency;
}

/// Only of the one who is invited.
class AnswerInvitation extends Command {
  const AnswerInvitation(
    super.id, {
    required this.pairId,
    required this.accept,
    this.currency,
  });

  final String pairId;
  final bool accept;

  /// That of the ledger as the user has seen it. Null from an app that does not
  /// show it.
  final Currency? currency;
}

/// Ends the pair for both. Its ledger can only be read then.
class BreakPair extends Command {
  const BreakPair(super.id, {required this.pairId});

  final String pairId;
}

/// Of the new records of the pair, the old ones do not change.
class SetDefaultShares extends Command {
  const SetDefaultShares(
    super.id, {
    required this.pairId,
    required this.shares,
  });

  final String pairId;
  final ShareSpec shares;
}

/// A purchase of the pair (UC-23). With [transactionId] it is what this
/// transaction of the user was for, with [accountId] a new one is recorded too:
/// only of an expense that the user has paid. The other one never sees them.
class RecordSharedExpense extends Command {
  const RecordSharedExpense(
    super.id, {
    required this.pairId,
    required this.amount,
    required this.date,
    required this.payer,
    required this.shares,
    this.whatFor,
    this.transactionId,
    this.accountId,
    this.expectStatus,
    this.isOtherCurrency,
  });

  final String pairId;

  /// Always positive. That of [transactionId], like [date].
  final Money amount;
  final LocalDate date;
  final Payer payer;
  final ShareSpec shares;
  final String? whatFor;
  final String? transactionId;
  final String? accountId;

  /// As in [Assign], only with [transactionId].
  final ExpectedStatus? expectStatus;

  /// The own money of it went from an account in another currency, or came to
  /// one. Never true with [transactionId] or [accountId]. Null is false. Only
  /// the user knows it.
  final bool? isOtherCurrency;
}

/// Only what changes is not null: the other one can have changed the rest. The
/// amount of its transaction stays.
class EditSharedExpense extends Command {
  const EditSharedExpense(
    super.id, {
    required this.expenseId,
    this.amount,
    this.date,
    this.payer,
    this.shares,
    this.whatFor,
    this.isOtherCurrency,
  });

  final String expenseId;
  final Money? amount;
  final LocalDate? date;
  final Payer? payer;
  final ShareSpec? shares;

  /// An empty one: it is not said any more.
  final String? whatFor;

  /// As in [RecordSharedExpense], but null leaves it.
  final bool? isOtherCurrency;
}

/// It stays in the history of the ledger, marked and not counted.
class DeleteSharedExpense extends Command {
  const DeleteSharedExpense(super.id, {required this.expenseId});

  final String expenseId;
}

/// Money that one of the pair gives the other to settle, a part or more of the
/// balance too. [transactionId] and [accountId] are as in [RecordSharedExpense],
/// also of money that the user gets.
class RecordSettlement extends Command {
  const RecordSettlement(
    super.id, {
    required this.pairId,
    required this.amount,
    required this.date,
    required this.payer,
    this.transactionId,
    this.accountId,
    this.expectStatus,
    this.isOtherCurrency,
  });

  final String pairId;

  /// Always positive. That of [transactionId], like [date].
  final Money amount;
  final LocalDate date;

  /// Who gives the money.
  final Payer payer;
  final String? transactionId;
  final String? accountId;

  /// As in [Assign], only with [transactionId].
  final ExpectedStatus? expectStatus;

  /// As in [RecordSharedExpense].
  final bool? isOtherCurrency;
}

/// As [EditSharedExpense].
class EditSettlement extends Command {
  const EditSettlement(
    super.id, {
    required this.settlementId,
    this.amount,
    this.date,
    this.payer,
    this.isOtherCurrency,
  });

  final String settlementId;
  final Money? amount;
  final LocalDate? date;
  final Payer? payer;
  final bool? isOtherCurrency;
}

/// As [DeleteSharedExpense].
class DeleteSettlement extends Command {
  const DeleteSettlement(super.id, {required this.settlementId});

  final String settlementId;
}

/// A what-if scenario (UC-19), or another content of the one [scenarioId]. A new
/// one is off.
class SaveScenario extends Command {
  const SaveScenario(
    super.id, {
    this.scenarioId,
    required this.name,
    required this.changes,
  });

  /// `id` in the payload, here and below.
  final String? scenarioId;
  final String name;
  final List<ScenarioChange> changes;
}

/// Shows its layer over the forecast, or hides it.
class ToggleScenario extends Command {
  const ToggleScenario(
    super.id, {
    required this.scenarioId,
    required this.enabled,
  });

  final String scenarioId;
  final bool enabled;
}

class DeleteScenario extends Command {
  const DeleteScenario(super.id, {required this.scenarioId});

  final String scenarioId;
}

/// Makes its changes a part of the plan. The scenario stays, off.
class ApplyScenario extends Command {
  const ApplyScenario(
    super.id, {
    required this.scenarioId,
    required this.reason,
  });

  final String scenarioId;
  final String reason;
}

/// A new parsing template, or another content of the one [templateId].
class SaveTemplate extends Command {
  const SaveTemplate(super.id, {this.templateId, required this.template});

  final String? templateId;
  final Template template;
}

/// What it has recorded stays.
class DeleteTemplate extends Command {
  const DeleteTemplate(super.id, {required this.templateId});

  final String templateId;
}

/// An app whose notifications are read on the phone of this session: a new one,
/// or other settings of it.
class SaveNotificationSource extends Command {
  const SaveNotificationSource(
    super.id, {
    required this.package,
    required this.appLabel,
    this.templateId,
    this.accountId,
    required this.silenceDays,
    required this.warningHidden,
  });

  final String package;

  /// Its name on this phone.
  final String appLabel;

  /// Null after its template was deleted.
  final String? templateId;

  /// Null after its account was archived.
  final String? accountId;

  /// After so many days without a notification there is a warning.
  final int silenceDays;

  /// Until the next notification.
  final bool warningHidden;
}

/// The app is not read on the phone of this session any more.
class DeleteNotificationSource extends Command {
  const DeleteNotificationSource(super.id, {required this.package});

  final String package;
}

class TerminateSession extends Command {
  const TerminateSession(super.id, {required this.sessionId});

  final String sessionId;
}
