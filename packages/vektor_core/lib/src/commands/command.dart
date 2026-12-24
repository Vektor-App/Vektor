import '../money/currency.dart';
import '../money/money.dart';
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

class TerminateSession extends Command {
  const TerminateSession(super.id, {required this.sessionId});

  final String sessionId;
}
