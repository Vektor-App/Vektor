import 'package:vektor_core/vektor_core.dart';
import 'package:vektor_server/src/engine/time_zone.dart';
import 'package:vektor_server/src/engine/user_state.dart';

/// Rows for the tests of the engine. Amounts are in whole euros.
const card = 'card';
const cash = 'cash';
const savings = 'savings';

Money eur(num amount) => Money((amount * 100).round(), currencies['EUR']!);

/// `day('12-15')` is in 2026, a date with a year is used as it is.
LocalDate day(String text) =>
    LocalDate.parse(text.length == 5 ? '2026-$text' : text);

/// `at('12-15 18:00')`, in UTC.
DateTime at(String text) {
  final [date, time] = text.split(' ');

  return DateTime.parse('${day(date)}T$time:00Z');
}

UserState state({
  String timeZone = 'Etc/UTC',
  List<Account> accounts = const [
    Account(id: card, type: AccountType.everyday),
  ],
  List<BalanceSnapshot> snapshots = const [],
  List<Transaction> transactions = const [],
  List<Transfer> transfers = const [],
  List<ReviewItem> reviewItems = const [],
  List<NotificationSource> sources = const [],
  List<PlanItem> planItems = const [],
  List<PeriodRef> periods = const [],
  List<ConfirmedPayout> payouts = const [],
  List<ItemMark> itemMarks = const [],
  List<Deviation> deviations = const [],
  List<(String, String)> dismissedPairs = const [],
  List<Money> reserveEntries = const [],
  List<SavingsEvent> savingsEvents = const [],
  List<DebtRecord> debts = const [],
  List<SharedRecord> shared = const [],
  List<Scenario> scenarios = const [],
}) => UserState(
  rev: 1,
  currency: currencies['EUR']!,
  timeZone: TimeZone(timeZone),
  accounts: accounts,
  snapshots: snapshots,
  transactions: transactions,
  transfers: transfers,
  reviewItems: reviewItems,
  sources: sources,
  planItems: planItems,
  periods: periods,
  payouts: payouts,
  itemMarks: itemMarks,
  deviations: deviations,
  dismissedPairs: dismissedPairs,
  reserveEntries: reserveEntries,
  savingsEvents: savingsEvents,
  debts: debts,
  shared: shared,
  scenarios: scenarios,
);

/// An available balance of a notification or a manual entry.
BalanceSnapshot balance(
  num amount,
  String moment, {
  String id = 'balance',
  String account = card,
  BalanceSource source = BalanceSource.manual,
  bool isPosted = false,
  String? recorded,
  String? transactionId,
}) => BalanceSnapshot(
  id: id,
  accountId: account,
  amount: eur(amount),
  isPosted: isPosted,
  source: source,
  moment: SnapshotMoment(at(moment), 1),
  recordedAt: at(recorded ?? moment),
  transactionId: transactionId,
);

/// The posted balance of a statement for the day before [end], in UTC.
BalanceSnapshot statement(num amount, {required String end}) => BalanceSnapshot(
  id: 'statement',
  accountId: card,
  amount: eur(amount),
  isPosted: true,
  source: BalanceSource.statement,
  moment: SnapshotMoment(at('$end 00:00'), 0),
  recordedAt: at('12-20 12:00'),
);

/// With only a date in [when] it is a statement line.
Transaction tx(
  num amount,
  String when, {
  String id = 'tx',
  String account = card,
  BalanceSource source = BalanceSource.notification,
  TransactionStatus status = TransactionStatus.posted,
  Assignment? assignment,
  String? transferId,
  String? mergedInto,
  bool isDeleted = false,
  String? discrepancyOf,
  String? notificationKey,
  String? statementKey,
  String? importId,
  String? deviceId,
}) => Transaction(
  id: id,
  accountId: account,
  amount: eur(amount),
  source: source,
  occurredAt: when.contains(' ') ? at(when) : null,
  occurredOn: day(when.split(' ').first),
  status: status,
  assignment: assignment,
  transferId: transferId,
  mergedInto: mergedInto,
  isDeleted: isDeleted,
  discrepancyOf: discrepancyOf,
  notificationKey: notificationKey,
  statementKey: statementKey,
  importId: importId,
  deviceId: deviceId,
);

DebtRecord debt(
  DebtKind kind,
  num amount,
  String date, {
  String id = 'debt',
  String person = 'robin',
  bool isActive = true,
  String? expected,
  String? transactionId,
}) => DebtRecord(
  id: id,
  counterpartyId: person,
  isActive: isActive,
  kind: kind,
  amount: eur(amount),
  date: day(date),
  expectedDate: expected == null ? null : day(expected),
  transactionId: transactionId,
);

PeriodRef initialPeriod(String start, {String? next}) => PeriodRef(
  id: 'initial',
  kind: PeriodKind.initial,
  start: day(start),
  nextExpectedDate: next == null ? null : day(next),
);

/// An item with one version, in force since [from].
PlanItem item(String id, PlanItemData data, {String from = '2026-01-01'}) =>
    PlanItem(
      id: id,
      versions: [added(data, from: from)],
    );

PlanVersion added(PlanItemData data, {required String from}) => PlanVersion(
  id: 'version',
  kind: PlanVersionKind.added,
  effectiveFrom: day(from),
  data: data,
);

PlanVersion changed(PlanItemData data, {required String from}) => PlanVersion(
  id: 'version',
  kind: PlanVersionKind.changed,
  effectiveFrom: day(from),
  data: data,
);

MandatoryPayment payment(
  num amount, {
  PaymentFrequency frequency = const EveryPeriod(8),
  LocalDate? from,
  LocalDate? to,
}) => MandatoryPayment(
  name: 'Rent',
  amount: eur(amount),
  frequency: frequency,
  accountId: card,
  from: from,
  to: to,
);
