import 'package:vektor_core/vektor_core.dart';

import '../engine/balance_calculator.dart';
import '../engine/period_calendar.dart';
import '../engine/savings_ledger.dart';
import '../engine/state_loader.dart';
import '../engine/time_zone.dart';
import '../engine/user_state.dart';
import '../store/account_store.dart';
import '../limits.dart';
import '../store/duplicate_store.dart';
import '../store/import_store.dart';
import '../store/ledger_store.dart';
import '../store/savings_store.dart';
import '../store/scoped_db.dart';
import 'assignment_service.dart';
import 'discrepancy_resolver.dart';
import 'duplicate_matcher.dart';
import 'threshold.dart';
import 'transfer_matcher.dart';
import 'transfer_rules.dart';

/// A transaction to record. The account is active and [amount] is in its
/// currency.
class Incoming {
  const Incoming({
    required this.accountId,
    required this.currencyRole,
    required this.amount,
    required this.occurredAt,
    required this.source,
    this.sourceRef,
    this.notificationKey,
    this.merchant,
    this.isHold = false,
    this.deviceId,
    this.enteredId,
    this.intent,
    this.purpose,
  });

  final String accountId;
  final CurrencyRole currencyRole;
  final Money amount;
  final DateTime occurredAt;
  final BalanceSource source;

  /// What it was made from, for example a notification: that is recorded once.
  final String? sourceRef;
  final String? notificationKey;
  final String? merchant;
  final bool isHold;

  /// The phone that caught the notification.
  final String? deviceId;

  /// The transaction that was entered by hand instead of it.
  final String? enteredId;

  /// What the user chose. Null when it was not entered by hand: then the
  /// threshold decides.
  final EntryIntent? intent;

  /// The user also said what it was for.
  final Purpose? purpose;
}

/// A balance to record, under the same conditions.
class IncomingSnapshot {
  const IncomingSnapshot({
    required this.accountId,
    required this.currencyRole,
    required this.amount,
    required this.kind,
    required this.at,
    required this.source,
    this.transactionId,
  });

  final String accountId;
  final CurrencyRole currencyRole;
  final Money amount;
  final BalanceKind kind;
  final DateTime at;
  final BalanceSource source;

  /// The transaction that it came with and already has in it.
  final String? transactionId;
}

/// The lines and the balance of the statement [importId], which is recorded.
class IncomingStatement {
  const IncomingStatement({
    required this.importId,
    required this.accountId,
    required this.currencyRole,
    required this.lines,
    this.balance,
  });

  final String importId;
  final String accountId;
  final CurrencyRole currencyRole;
  final List<ImportLine> lines;
  final StatementBalance? balance;
}

typedef ImportedLine = ({ImportLineStatus status, bool isForReview});

/// The transfer that a new transaction is a side of.
class _Join {
  const _Join({
    required this.pair,
    this.to,
    required this.assignment,
    required this.isByRule,
    this.otherAccountId,
    this.again,
    this.isChanged = false,
  });

  /// The other side. Null while only a rule tells it.
  final Transaction? pair;

  /// The transfer of [pair], when it has one already.
  final Transfer? to;
  final Assignment? assignment;
  final bool isByRule;
  final String? otherAccountId;

  /// The rule that goes before the one that has set [to] aside.
  final TransferRule? again;

  /// [assignment] is not that of [to] any more.
  final bool isChanged;
}

/// Everything that changes a balance comes through here, in the order of the
/// spec (UC-18.6).
class Ingestor {
  Ingestor(this._clock, this._random)
    : _assignments = AssignmentService(_clock, _random);

  final Clock _clock;
  final RandomSource _random;
  final AssignmentService _assignments;

  /// Returns the id of the transaction, the old one if it is known.
  Future<String> recordTransaction(ScopedDb db, Incoming incoming) async {
    if (incoming.sourceRef case final sourceRef?) {
      final known = await findTransactionBySource(db, sourceRef);
      if (known != null) return known;
    }

    final state = (await StateLoader.load(db, role: incoming.currencyRole))!;
    final occurredAt = _momentOf(
      state,
      incoming.accountId,
      incoming.occurredAt,
      incoming.source,
    );
    final transaction = Transaction(
      id: _random.uuid(),
      accountId: incoming.accountId,
      amount: incoming.amount,
      source: incoming.source,
      occurredAt: occurredAt,
      occurredOn: state.timeZone.dateOf(occurredAt),
      status: incoming.isHold
          ? TransactionStatus.hold
          : TransactionStatus.posted,
      notificationKey: incoming.notificationKey,
      deviceId: incoming.deviceId,
      recordedRev: state.rev,
    );
    final isOfOutside = await _fitsOnlyOutside(db, state, transaction);
    final isForReview = switch (incoming.intent) {
      EntryIntent.everyday => false,
      EntryIntent.review => true,
      null =>
        isOfOutside ||
            await isLarge(db, incoming.currencyRole, incoming.amount.minor),
    };

    await insertTransaction(
      db,
      id: transaction.id,
      accountId: transaction.accountId,
      amount: transaction.amount.minor,
      occurredAt: occurredAt,
      occurredOn: '${transaction.occurredOn}',
      source: incoming.source.name,
      sourceRef: incoming.sourceRef,
      notificationKey: incoming.notificationKey,
      deviceId: incoming.deviceId,
      merchant: incoming.merchant,
      isHold: incoming.isHold,
      kind: isForReview ? 'large' : 'everyday',
    );

    await _apply(
      db,
      state,
      transaction,
      incoming.currencyRole,
      isForReview: isForReview,
      purpose: incoming.purpose,
      enteredId: incoming.enteredId,
    );

    return transaction.id;
  }

  /// Each line goes through the same rules as any other transaction. Returns what
  /// was done with it, and whether it waits in the "review" queue then.
  Future<List<ImportedLine>> recordStatement(
    ScopedDb db,
    IncomingStatement incoming,
  ) async {
    final IncomingStatement(
      :importId,
      :accountId,
      currencyRole: role,
      :balance,
    ) = incoming;
    final lines = StatementKey.withOwnIds(incoming.lines);
    final keys = StatementKey.ofAll(accountId, lines);
    final threshold = await loadThreshold(db, role);
    final state = (await StateLoader.load(db, role: role))!;
    final rules = await _rules(db, state, role);
    final known = {for (final t in state.transactions) ?t.statementKey};
    final done = <ImportedLine>[];
    final apart = await findKeptApart(db, accountId: accountId);
    final earlier = LineMatcher(state, accountId, importId);
    late final wereSetAside = findSetAside(db);
    late final savings = <SavingsTarget, int>{};
    final busy = Stopwatch()..start();
    var chunk = <NewLine>[];
    var isCounted = false;

    Future<void> flush() async {
      if (chunk.isEmpty) return;

      await insertLines(
        db,
        chunk,
        importId: importId,
        accountId: accountId,
        at: _clock.now(),
      );
      chunk = [];
    }

    for (final (i, key) in keys.indexed) {
      if (busy.elapsed > importSlice) {
        // The other requests have their turn.
        await Future<void>.delayed(Duration.zero);
        busy.reset();
      }

      final line = lines[i];

      if (known.contains(key) ||
          StatementKey.near(
            accountId,
            line,
            matchingDays,
          ).any(known.contains)) {
        done.add((status: ImportLineStatus.known, isForReview: false));
        continue;
      }

      final transaction = Transaction(
        id: _random.uuid(),
        accountId: accountId,
        amount: line.amount,
        source: BalanceSource.statement,
        occurredAt: switch (line.occurredAt) {
          null => null,
          final at => _notLater(state, accountId, at),
        },
        occurredOn: line.occurredOn,
        statementKey: key,
        externalId: line.externalId,
        importId: importId,
        recordedRev: state.rev,
      );
      final keptApart = apart[(line.amount.minor, line.occurredOn)] ?? const {};
      final isOfOutside = _isOnlyOfOutside(state, transaction, keptApart);
      final isLarge = isAbove(threshold, line.amount.minor) || isOfOutside;
      final hold = earlier.holdFor(transaction);
      final first =
          hold ??
          earlier.corrected(transaction) ??
          earlier.candidate(transaction) ??
          _decided(state, transaction, isLabelled: isLarge);
      final join = first != null || isOfOutside
          ? null
          : await _findJoin(
              db,
              state,
              transaction,
              rules,
              keptApart,
              threshold: threshold,
              isEveryday: false,
              wasSetAside: (id) async => (await wereSetAside).contains(id),
            );
      final transfer = join == null
          ? null
          : _transferOf(transaction, _chosenAgain(state, savings, join));

      chunk.add((
        id: transaction.id,
        key: key,
        line: line,
        occurredAt: transaction.occurredAt,
        isLarge: isLarge,
        reviewItemId: first != null || join == null && isLarge
            ? _random.uuid()
            : null,
        firstId: first?.id,
        transfer: transfer,
      ));

      if (first != null) earlier.take(first);
      state.add(transaction, firstId: first?.id);
      if (transfer != null) _addTransfer(state, transfer);

      if (chunk.length == importChunk) {
        await flush();
        if (!isCounted) await refreshStatistics(db);
        isCounted = true;
      }

      done.add((
        status: first == null
            ? ImportLineStatus.added
            : hold != null
            ? ImportLineStatus.hold
            : ImportLineStatus.duplicate,
        isForReview:
            first == null && (join == null ? isLarge : join.assignment == null),
      ));
    }

    await flush();

    if (balance != null) {
      await _record(
        db,
        state,
        BalanceSnapshot(
          id: _random.uuid(),
          accountId: accountId,
          amount: balance.amount,
          isPosted: true,
          source: BalanceSource.statement,
          moment: SnapshotMoment(
            state.timeZone.startOf(dayAfter(balance.date)),
            0,
            date: balance.date,
          ),
          recordedAt: _clock.now(),
        ),
        role,
        importId: importId,
      );
    }

    return done;
  }

  /// What [_chooseAgain] does with [join], when it can. [savings]: what is in
  /// the goals and the cushion with the lines until now.
  _Join _chosenAgain(
    UserState state,
    Map<SavingsTarget, int> savings,
    _Join join,
  ) {
    int savedIn(SavingsTarget target) =>
        savings[target] ??= SavingsLedger.sumOf(state, target).minor;
    void change(Assignment? assignment, int sign) {
      if (assignment case ToSavings(:final splits)) {
        for (final Split(:target, :amount) in splits) {
          savings[target] = savedIn(target) + sign * amount.minor;
        }
      }
    }

    final _Join(:pair, :to, :assignment, :again) = join;

    if (again == null) {
      if (to == null) change(assignment, 1);

      return join;
    }

    final next = ToSavings([Split(again.target, again.amount)]);
    final before = {
      if (assignment case ToSavings(:final splits))
        for (final Split(:target) in splits) target,
    };
    change(assignment, -1);
    change(next, 1);

    // The money is spent already.
    if (before.any((target) => savedIn(target) < 0)) {
      change(next, -1);
      change(assignment, 1);

      return join;
    }

    return _Join(
      pair: pair,
      to: to,
      assignment: next,
      isByRule: true,
      isChanged: true,
    );
  }

  /// What [_join] writes for [t] with [join], to write it with other lines.
  NewTransfer _transferOf(Transaction t, _Join join) {
    final _Join(:pair, :to, :assignment, :isChanged) = join;
    final (debit, credit) = t.amount.isNegative ? (t, pair) : (pair, t);
    final was = to == null ? pair?.assignment : to.assignment;
    final isNew = to == null || isChanged;

    return (
      transfer: StoredTransfer(
        id: to?.id ?? _random.uuid(),
        debitId: debit?.id,
        creditId: credit?.id,
        assignment: assignment,
        isByRule: join.isByRule,
        otherAccountId: join.otherAccountId,
      ),
      joined: [t.id, if (to == null) ?pair?.id],
      history: [
        for (final (id, was) in [
          (t.id, null),
          if (pair != null) (pair.id, was),
        ])
          if (!AssignmentService.isSame(was, assignment))
            (
              id: _random.uuid(),
              transactionId: id,
              was: was,
              became: assignment,
            ),
      ],
      isSettled: isNew && assignment != null,
      reviewItemId: isNew && assignment == null ? _random.uuid() : null,
    );
  }

  static void _addTransfer(UserState state, NewTransfer transfer) {
    final StoredTransfer(
      :id,
      :debitId,
      :creditId,
      :assignment,
      :isByRule,
      :otherAccountId,
    ) = transfer.transfer;

    for (final side in transfer.joined) {
      state.join(
        state.byId[side]!,
        Transfer(
          id: id,
          assignment: assignment,
          debitId: debitId,
          creditId: creditId,
          otherAccountId: otherAccountId,
          isByRule: isByRule,
        ),
      );
    }
  }

  /// The rest of the rules for [transaction], which is recorded and does not
  /// count yet in [state]. A possible duplicate waits: the rules after that are
  /// for one that counts.
  Future<void> _apply(
    ScopedDb db,
    UserState state,
    Transaction transaction,
    CurrencyRole role, {
    required bool isForReview,
    required Purpose? purpose,
    String? enteredId,
    bool isAsked = false,
  }) async {
    final first = _firstOf(
      state,
      transaction,
      isLabelled: isForReview || purpose != null,
      enteredId: enteredId,
    );
    Future<void> choose() => _assignments.choose(
      db,
      transaction.id,
      purpose!.assignment,
      otherAccountId: purpose.otherAccountId,
    );

    if (first != null) {
      if (purpose != null) {
        final error = await db.attempt(choose, isTrial: true);
        if (error != null) throw error;
      }

      await insertDuplicate(
        db,
        id: _random.uuid(),
        laterId: transaction.id,
        firstId: first.id,
        purpose: purpose,
      );

      return;
    }

    if (purpose == null &&
        (isAsked ||
            await _fitsOnlyOutside(db, state, transaction) ||
            !await _joinTransfer(
              db,
              state,
              transaction,
              role,
              // An entry by hand is for the review or everyday, as the user said.
              isEveryday:
                  !isForReview && transaction.source == BalanceSource.manual,
            )) &&
        isForReview) {
      await insertReviewItem(
        db,
        id: _random.uuid(),
        kind: ReviewItemKind.large.name,
        transactionId: transaction.id,
      );
    }

    if (purpose != null) await choose();
  }

  /// Writes what is left of the unknown transactions after a command has changed
  /// something, see [DiscrepancyResolver.resolve].
  Future<void> resolveUnknown(ScopedDb db) async {
    for (final name in await findUnknownRoles(db)) {
      final role = CurrencyRole.values.byName(name);
      final state = await StateLoader.load(db, role: role);
      if (state == null) continue;

      final threshold = await loadThreshold(db, role);
      final resolved = DiscrepancyResolver.resolve(state, threshold: threshold);

      for (final (:snapshot, :first, :unknown, :rest) in resolved) {
        for (final MapEntry(key: t, value: left) in unknown.entries) {
          if (t.isDeleted) continue;

          // It can wait again after the answer was undone.
          final isDone =
              left.minor != 0 ||
              !state.reviewItems.any((item) => item.transactionId == t.id);
          if (left == t.amount && isDone) continue;

          await _setRemaining(db, state, t, left, isFirst: t == first);
        }

        if (rest.minor != 0) {
          await _insertUnknown(db, snapshot, rest, state.timeZone);
        }
      }
    }
  }

  Future<void> _setRemaining(
    ScopedDb db,
    UserState state,
    Transaction unknown,
    Money left, {
    required bool isFirst,
  }) async {
    final isDecided = unknown.assignment != null;
    await setRemaining(
      db,
      unknown.id,
      left.minor,
      // Until the user decides, another one is only what is left now.
      isWhole: !isFirst && !isDecided && left.minor != 0,
    );

    if (isDecided) {
      await insertTransactionHistory(
        db,
        id: _random.uuid(),
        transactionId: unknown.id,
        at: _clock.now(),
        field: 'amount',
        was: unknown.amount.toJson(),
        became: left.toJson(),
      );
    } else if (left.minor != 0 &&
        !state.reviewItems.any((item) => item.transactionId == unknown.id)) {
      await _askAbout(db, unknown.id);
    }
  }

  Future<void> _insertUnknown(
    ScopedDb db,
    BalanceSnapshot snapshot,
    Money difference,
    TimeZone timeZone,
  ) async {
    final SnapshotMoment(:at, :date) = snapshot.moment;
    final id = _random.uuid();
    await insertTransaction(
      db,
      id: id,
      accountId: snapshot.accountId,
      amount: difference.minor,
      occurredAt: date == null ? at : null,
      occurredOn: '${date ?? timeZone.dateOf(at)}',
      source: snapshot.source.name,
      kind: 'discrepancy',
      discrepancyOf: snapshot.id,
    );
    await _askAbout(db, id);
  }

  Future<void> _askAbout(ScopedDb db, String unknownId) => insertReviewItem(
    db,
    id: _random.uuid(),
    kind: ReviewItemKind.discrepancy.name,
    transactionId: unknownId,
  );

  /// The records that are not in the calculation for [snapshot], see
  /// [BalanceSnapshot.unseen]. Of the merged ones, which only become more, those
  /// that an earlier balance has for sure are left out: they are in none after it.
  static Map<String, String?> _unseenBy(
    UserState state,
    BalanceSnapshot snapshot,
  ) {
    final uncounted = state.uncountedOf(snapshot.accountId);
    final others = state.snapshots.where(
      (other) => other.accountId == snapshot.accountId,
    );

    return {
      for (final t in state.transactions)
        if (t.accountId == snapshot.accountId &&
            t.discrepancyOf == null &&
            !t.isCancelled &&
            !t.isDeleted)
          if (!BalanceCalculator.isIncluded(state, snapshot, t))
            t.id: t.id
          else if (uncounted[t.id] case final instead?
              when t.mergedInto == null ||
                  !others.any(
                    (other) => DiscrepancyResolver.hasSurely(state, other, t),
                  ))
            t.id: instead,
      for (final line in DiscrepancyResolver.linesOfLast(state, snapshot))
        line.id: null,
    };
  }

  /// The transaction that [late] may be the same as.
  static Transaction? _firstOf(
    UserState state,
    Transaction late, {
    required bool isLabelled,
    String? enteredId,
  }) =>
      (enteredId == null
          ? null
          : state
                .transactionsOf(late.accountId)
                .where((t) => state.purchaseOf(t).has(enteredId))
                .firstOrNull) ??
      DuplicateMatcher.holdFor(state, late) ??
      DuplicateMatcher.corrected(state, late) ??
      DuplicateMatcher.candidate(state, late) ??
      _decided(state, late, isLabelled: isLabelled);

  /// The unknown transaction of a balance that the user has already decided
  /// about, when [late] can be the same. One without a purpose does not change
  /// a transfer.
  static Transaction? _decided(
    UserState state,
    Transaction late, {
    required bool isLabelled,
  }) {
    final unknown = DiscrepancyResolver.decidedArrival(state, late);

    return isLabelled || unknown?.amount == late.amount ? unknown : null;
  }

  /// The rules for a transaction that was a possible duplicate, or merged, and
  /// is not any more. Those of [next] have their turn after it. [isAsked]: only
  /// the user can say what it was for. A [purpose] that cannot be set is an
  /// error with [isStrict], else the user has to say it again.
  Future<void> settle(
    ScopedDb db,
    String id, {
    Purpose? purpose,
    Set<String> next = const {},
    bool isAsked = false,
    bool isStrict = false,
  }) async {
    final stored = (await findTransaction(db, id))!;
    final account = (await findAccount(db, stored.accountId))!;
    final role = CurrencyRole.values.byName(account.currencyRole);
    final state = (await StateLoader.load(db, role: role, without: next))!;
    final transaction = state
        .transactionsOf(stored.accountId)
        .where((t) => t.id == id)
        .firstOrNull;
    // A cancelled hold.
    if (transaction == null) return;

    Future<void> ask() async {
      await setForReview(db, id);
      await _apply(
        db,
        state,
        transaction,
        role,
        isForReview: true,
        purpose: null,
        isAsked: true,
      );
    }

    if (isAsked) return ask();

    final isForReview =
        stored.kind == 'large' ||
        !stored.isManual && await _fitsOnlyOutside(db, state, transaction);
    Future<void> apply() => _apply(
      db,
      state,
      transaction,
      role,
      isForReview: isForReview,
      purpose: purpose,
    );

    if (purpose == null) return apply();

    Future<void> choose() async {
      if (_isPaid(state, purpose.assignment) ||
          _isDeleted(state, purpose.assignment)) {
        throw const DomainError(DomainErrorCode.alreadyReviewed);
      }

      await apply();
    }

    if (isStrict) return choose();

    if (await db.attempt(choose) != null) await ask();
  }

  /// Whether [assignment] is an event that the user has deleted since.
  static bool _isDeleted(UserState state, Assignment assignment) =>
      assignment is EventSpend &&
      state.planItems.any(
        (item) =>
            item.id == assignment.itemId &&
            item.made.lastOrNull?.kind == PlanVersionKind.deleted,
      );

  /// Whether [assignment] is a payment that the user has marked since.
  static bool _isPaid(UserState state, Assignment assignment) =>
      assignment is PaymentPaid &&
      state.planItems
          .where((item) => item.id == assignment.itemId)
          .map(
            (item) =>
                PeriodCalendar.markOf(state, item, assignment.occurrence)?.kind,
          )
          .any((kind) => kind != null && kind != MarkKind.carried);

  /// The transaction was corrected or is gone: what may be the same as it is
  /// compared again.
  Future<void> release(ScopedDb db, String id, {bool isGone = false}) async {
    final pairs = await findWaitingDuplicates(db, id);

    final instead = pairs.where((pair) => pair.firstId == id).firstOrNull;

    if (isGone && instead != null) {
      await takePlace(db, instead.laterId, goneId: id);
    }

    for (final pair in pairs) {
      await setResolved(db, pair.id);
    }

    final next = {for (final pair in pairs) pair.laterId};

    for (final (:laterId, :purpose, id: _, status: _, firstId: _) in pairs) {
      next.remove(laterId);

      await settle(db, laterId, purpose: purpose, next: next);
    }
  }

  /// The transaction [id], of which nothing was ever said, was corrected: it can
  /// be the same as another one now, or a side of a transfer.
  Future<void> compareAgain(ScopedDb db, String id) async {
    final stored = (await findTransaction(db, id))!;

    if (!stored.isCounted ||
        stored.isMerged ||
        stored.isInTransfer ||
        stored.kind == 'discrepancy' ||
        await wasAssigned(db, id)) {
      return;
    }

    final account = (await findAccount(db, stored.accountId))!;
    final role = CurrencyRole.values.byName(account.currencyRole);
    final state = (await StateLoader.load(db, role: role))!;
    final transaction = state
        .transactionsOf(stored.accountId)
        .firstWhere((t) => t.id == id);
    if (state.isAwaited(transaction)) return;

    final isLarge = stored.kind == 'large';
    final isMatched =
        _firstOf(state, transaction, isLabelled: isLarge) != null ||
        await _findJoin(
              db,
              state,
              transaction,
              await _rules(db, state, role),
              await _keptApart(db, transaction),
              threshold: await loadThreshold(db, role),
              isEveryday: !isLarge && stored.isManual,
              wasSetAside: (id) => findWasSetAside(db, id),
            ) !=
            null;
    if (!isMatched) return;

    // It is asked about again, or not at all.
    await resolveReviewItems(db, id);
    await settle(db, id);
  }

  /// Whether the only other side of the debit [t] is money that is not from an
  /// own account, as the user has said. Then only the user can join the two, and
  /// a rule must not set the same amount aside again.
  static Future<bool> _fitsOnlyOutside(
    ScopedDb db,
    UserState state,
    Transaction t,
  ) async {
    if (!t.amount.isNegative ||
        TransferMatcher.pair(state, t, withOutside: true) == null) {
      return false;
    }

    return _isOnlyOfOutside(state, t, await _keptApart(db, t));
  }

  static bool _isOnlyOfOutside(
    UserState state,
    Transaction t,
    Set<(String, LocalDate)> apart,
  ) =>
      t.amount.isNegative &&
      TransferMatcher.pair(state, t, apart: apart) == null &&
      TransferMatcher.pair(state, t, apart: apart, withOutside: true) != null;

  static Future<Set<(String, LocalDate)>> _keptApart(
    ScopedDb db,
    Transaction t,
  ) async =>
      (await findKeptApart(db, accountId: t.accountId))[(
        t.amount.minor,
        t.occurredOn,
      )] ??
      const {};

  /// Whether [t], which is not in [state] yet, is a side of a transfer.
  Future<bool> _joinTransfer(
    ScopedDb db,
    UserState state,
    Transaction t,
    CurrencyRole role, {
    required bool isEveryday,
  }) async {
    final join = await _findJoin(
      db,
      state,
      t,
      await _rules(db, state, role),
      await _keptApart(db, t),
      threshold: await loadThreshold(db, role),
      isEveryday: isEveryday,
      wasSetAside: (id) => findWasSetAside(db, id),
    );
    if (join != null) await _join(db, t, join);

    return join != null;
  }

  /// The transfer that [t] is a side of: with the other side, or by one of
  /// [rules]. A transfer is one event, the rules and the threshold are for the
  /// whole of it. [apart]: see `findKeptApart`. [isEveryday]: the user says so.
  Future<_Join?> _findJoin(
    ScopedDb db,
    UserState state,
    Transaction t,
    List<TransferRule> rules,
    Set<(String, LocalDate)> apart, {
    required int? threshold,
    required bool isEveryday,
    required Future<bool> Function(String id) wasSetAside,
  }) async {
    // The user has deleted the transfer of an expense and calls it everyday
    // spending: that is stronger than a rule.
    final isSpent = isEveryday && t.amount.isNegative;
    var pair = TransferMatcher.pair(state, t, apart: apart);

    // Applied only once: not after its assignment was cancelled.
    Future<TransferRule?> ruleFor(Transaction? pair) async {
      final rule = _match(rules, t, pair);

      return rule != null && pair != null && await wasSetAside(pair.id)
          ? null
          : rule;
    }

    // What the user has answered in the review is stronger than a rule: another
    // expense is the other side then, or none.
    if (pair != null && TransferMatcher.isAnsweredEveryday(pair)) {
      final other = TransferMatcher.pair(
        state,
        t,
        apart: apart,
        withoutEveryday: true,
      );

      if (await ruleFor(pair) != null ||
          other != null && _match(rules, t, other) != null) {
        pair = other;
      }
    }

    if (pair?.transferId != null) {
      final transfer = state.transferOf(pair!)!;

      if (isSpent &&
          transfer.isByRule &&
          apart.contains((pair.accountId, pair.occurredOn))) {
        return null;
      }

      final rule = transfer.isByRule && t.amount.isNegative
          ? _match(rules, t, pair)
          : null;

      return _Join(
        pair: pair,
        to: transfer,
        assignment: transfer.assignment,
        isByRule: transfer.isByRule,
        again: rule?.fromAccountId == null ? null : rule,
      );
    }

    var rule = await ruleFor(pair);

    if (pair == null && rule != null) {
      final to = rule.toAccountId;
      if (isSpent && apart.any((side) => side.$1 == to)) return null;

      // For a rule it is a transfer, also when the user has kept its sides apart:
      // the money must not count on both of them.
      pair = TransferMatcher.pair(
        state,
        t,
        otherAccountId: t.amount.isNegative ? rule.toAccountId : null,
        withoutEveryday: true,
      );
      if (pair != null && await _isCalledEveryday(db, state, pair)) pair = null;
      if (pair != null) rule = await ruleFor(pair);
      if (rule == null) return null;
    }

    if (pair == null && rule == null) return null;

    final accounts = {t.accountId, ?pair?.accountId};
    final waits =
        rule == null &&
        state.activeAccounts.any(
          (account) =>
              accounts.contains(account.id) &&
              account.type == AccountType.savings,
        ) &&
        isAbove(threshold, t.amount.minor);

    return _Join(
      pair: pair,
      assignment: rule != null
          ? ToSavings([Split(rule.target, rule.amount)])
          : waits
          ? null
          : const OwnTransfer(),
      isByRule: rule != null,
      otherAccountId: rule != null && t.amount.isNegative
          ? rule.toAccountId
          : null,
    );
  }

  Future<void> _join(ScopedDb db, Transaction t, _Join join) async {
    final _Join(:pair, :to, :again) = join;

    if (to == null) {
      return _assignments.setTransfer(
        db,
        t.id,
        pairId: pair?.id,
        assignment: join.assignment,
        isByRule: join.isByRule,
        otherAccountId: join.otherAccountId,
      );
    }

    if (again == null || !await _chooseAgain(db, t, pair!, again)) {
      await _assignments.attach(db, t.id, to: pair!.id);
    }
  }

  /// The expense [t] is the second side of the transfer of [credit], which a rule
  /// for any account has set aside: [rule] names its account and goes before
  /// that. False when the money is spent already.
  Future<bool> _chooseAgain(
    ScopedDb db,
    Transaction t,
    Transaction credit,
    TransferRule rule,
  ) async {
    try {
      await _assignments.setTransfer(
        db,
        t.id,
        pairId: credit.id,
        assignment: ToSavings([Split(rule.target, rule.amount)]),
        isByRule: true,
        otherAccountId: null,
      );

      return true;
    } on DomainError catch (error) {
      if (error.code == DomainErrorCode.savingsUsed) return false;

      rethrow;
    }
  }

  /// Entered by hand as such, also when it is merged into the word of the bank,
  /// or called so in the review.
  Future<bool> _isCalledEveryday(
    ScopedDb db,
    UserState state,
    Transaction t,
  ) async {
    if (!t.amount.isNegative) return false;

    if (t.assignment != null) return t.assignment is Everyday;

    for (final Transaction(:id) in state.purchaseOf(t).records) {
      final stored = (await findTransaction(db, id))!;
      if (stored.isManual && stored.kind == 'everyday') return true;
    }

    return false;
  }

  static TransferRule? _match(
    List<TransferRule> rules,
    Transaction t,
    Transaction? pair,
  ) => TransferRules.match(
    rules,
    debit: t.amount.isNegative ? t : pair,
    credit: t.amount.isNegative ? pair : t,
  );

  Future<List<TransferRule>> _rules(
    ScopedDb db,
    UserState state,
    CurrencyRole role,
  ) async {
    if (role != CurrencyRole.primary) return const [];

    final today = state.timeZone.dateOf(_clock.now());

    return [
      for (final (:rule, id: _) in await loadTransferRules(db, state.currency))
        // The goal may be gone or on another account by now.
        if (SavingsLedger.accountOf(state, rule.target, today) ==
            rule.toAccountId)
          rule,
    ];
  }

  Future<void> recordSnapshot(ScopedDb db, IncomingSnapshot incoming) async {
    final state = (await StateLoader.load(db, role: incoming.currencyRole))!;
    if (_isRepeated(state, incoming)) return;

    final at = _momentOf(
      state,
      incoming.accountId,
      incoming.at,
      incoming.source,
    );

    await _record(
      db,
      state,
      BalanceSnapshot(
        id: _random.uuid(),
        accountId: incoming.accountId,
        amount: incoming.amount,
        isPosted: incoming.kind == BalanceKind.posted,
        source: incoming.source,
        moment: SnapshotMoment(at, 1),
        recordedAt: _clock.now(),
        transactionId: incoming.transactionId,
      ),
      incoming.currencyRole,
    );
  }

  Future<void> _record(
    ScopedDb db,
    UserState state,
    BalanceSnapshot snapshot,
    CurrencyRole role, {
    String? importId,
  }) async {
    final SnapshotMoment(:at, :date) = snapshot.moment;
    final threshold = await loadThreshold(db, role);
    final isFreshest = DiscrepancyResolver.isFreshest(state, snapshot);

    if (isFreshest) {
      final after = DiscrepancyResolver.linesAfter(
        state,
        snapshot,
        threshold: threshold,
      );

      for (final MapEntry(key: BalanceSnapshot(:id, :unseen), value: lines)
          in after.entries) {
        final ids = {for (final line in lines) line.id: line.id};
        await insertUnseen(db, id, ids);
        unseen.addAll(ids);
      }
    }

    await insertSnapshot(
      db,
      id: snapshot.id,
      accountId: snapshot.accountId,
      amount: snapshot.amount.minor,
      kind:
          (snapshot.isPosted ? BalanceKind.posted : BalanceKind.available).name,
      source: snapshot.source.name,
      at: at,
      recordedAt: snapshot.recordedAt,
      transactionId: snapshot.transactionId,
      date: date,
      importId: importId,
      // Another one is not compared with anything.
      unseen: isFreshest ? _unseenBy(state, snapshot) : const {},
    );

    final difference = _compare(state, snapshot);

    // A small one needs no transaction: everyday spending is computed from the
    // balances.
    if (difference != null &&
        difference.minor != 0 &&
        isAbove(threshold, difference.minor)) {
      await _insertUnknown(db, snapshot, difference, state.timeZone);
    }
  }

  /// The same message on the other phone of the user says nothing new, and it
  /// can come after later ones.
  static bool _isRepeated(UserState state, IncomingSnapshot incoming) {
    final purchase = state
        .transactionsOf(incoming.accountId)
        .map(state.purchaseOf)
        .where((purchase) => purchase.has(incoming.transactionId))
        .firstOrNull;
    if (purchase == null || incoming.transactionId == null) return false;

    final phone = purchase.records
        .firstWhere((record) => record.id == incoming.transactionId)
        .deviceId;

    return state.snapshots.any(
      (snapshot) =>
          snapshot.amount == incoming.amount &&
          snapshot.isPosted == (incoming.kind == BalanceKind.posted) &&
          purchase.records.any(
            (record) =>
                record.id == snapshot.transactionId && record.deviceId != phone,
          ),
    );
  }

  /// Two notifications can have the same time: the second one is after the
  /// balance of the first.
  DateTime _momentOf(
    UserState state,
    String ofAccount,
    DateTime moment,
    BalanceSource source,
  ) {
    var at = _notLater(state, ofAccount, moment);
    if (source != BalanceSource.notification) return at;

    while (state.snapshots.any(
      (snapshot) =>
          snapshot.transactionId != null &&
          snapshot.moment.compareTo(SnapshotMoment(at, 1)) == 0,
    )) {
      at = at.add(const Duration(microseconds: 1));
    }

    return at;
  }

  /// [moment], or the current one if the clock of a phone is ahead. Then it is
  /// also after every balance of the account: the commands of a batch can come at
  /// the same moment, and an expense must not get into the balance that was
  /// entered before it.
  DateTime _notLater(UserState state, String ofAccount, DateTime moment) {
    var latest = _clock.now();
    if (!moment.isAfter(latest)) return moment;

    for (final BalanceSnapshot(:accountId, moment: SnapshotMoment(:at, :rank))
        in state.snapshots) {
      // The end of a statement day can still be ahead.
      if (accountId == ofAccount && rank == 1 && !at.isBefore(latest)) {
        latest = at.add(const Duration(microseconds: 1));
      }
    }

    return latest;
  }

  /// Null also when the calculated balance is beyond the range of [Money]: the
  /// new balance is what corrects it.
  Money? _compare(UserState state, BalanceSnapshot snapshot) {
    try {
      return DiscrepancyResolver.compare(state, snapshot);
    } on RangeError {
      return null;
    }
  }
}
