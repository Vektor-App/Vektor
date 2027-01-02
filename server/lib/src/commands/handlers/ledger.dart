import 'package:vektor_core/vektor_core.dart';

import '../../engine/state_loader.dart';
import '../../engine/time_zone.dart';
import '../../ledger/assignment_service.dart';
import '../../ledger/ingestor.dart';
import '../../limits.dart';
import '../../store/account_store.dart';
import '../../store/duplicate_store.dart';
import '../../store/exchange_store.dart';
import '../../store/import_store.dart';
import '../../store/ledger_store.dart';
import '../../store/notification_source_store.dart';
import '../../store/period_store.dart';
import '../../store/scoped_db.dart';
import '../../store/settings_store.dart';
import '../../store/state_store.dart';
import '../../store/template_store.dart';
import '../account_currency.dart';
import '../command_handler.dart';

/// The moment and the day of a transaction, or only its day.
typedef _When = ({DateTime? at, LocalDate on});

class LedgerHandler implements CommandHandler {
  LedgerHandler(this._clock, this._random)
    : _ingestor = Ingestor(_clock, _random),
      _assignments = AssignmentService(_clock, _random);

  final Clock _clock;
  final RandomSource _random;
  final Ingestor _ingestor;
  final AssignmentService _assignments;

  @override
  Future<Object?> handle(ScopedDb db, Command command) => switch (command) {
    RecordTransaction() => _recordTransaction(db, command),
    EditTransaction() => _editTransaction(db, command),
    DeleteTransaction() => _deleteTransaction(db, command),
    RecordBalance() => _recordBalance(db, command),
    RecordNotification() => _recordNotification(db, command),
    ImportStatement() => _importStatement(db, command.request),
    _ => throw ArgumentError.value(command, 'command'),
  };

  Future<Object?> _recordTransaction(
    ScopedDb db,
    RecordTransaction command,
  ) async {
    final role = await _checkAccount(db, command.accountId, command.amount);

    // Each of these has a command that makes one.
    if (command.assignment is Debt ||
        command.assignment is Exchange ||
        command.assignment?.sharedRecordId != null) {
      throw DomainError.invalidPayload('payload.assignment');
    }

    if (command.amount.minor == 0) {
      throw const DomainError(DomainErrorCode.zeroAmount);
    }

    await _checkMoment(db, command.occurredAt, 'payload.occurredAt');

    if (command.replacesReviewItemId case final id?) {
      final status = await findUnrecognizedStatus(db, id);
      if (status == null) throw const DomainError(DomainErrorCode.notFound);

      // Another device may have entered the same notification.
      if (status != 'waiting') {
        throw const DomainError(DomainErrorCode.alreadyReviewed);
      }
    }

    final id = await _ingestor.recordTransaction(
      db,
      Incoming(
        accountId: command.accountId,
        currencyRole: role,
        amount: command.amount,
        occurredAt: command.occurredAt,
        source: BalanceSource.manual,
        intent: command.intent,
        purpose: switch (command.assignment) {
          null => null,
          final assignment => (
            assignment: assignment,
            otherAccountId: command.otherAccountId,
          ),
        },
      ),
    );

    if (command.replacesReviewItemId case final itemId?) {
      await setEntered(db, itemId, transactionId: id);
    }

    final transfer = await findTransferOf(db, id);

    return {
      'transactionId': id,
      'otherSideId': ?transfer?.sides.where((side) => side != id).firstOrNull,
    };
  }

  Future<Object?> _editTransaction(ScopedDb db, EditTransaction command) async {
    final EditTransaction(transactionId: id) = command;
    final assignment = await findAssignment(db, id);

    if (assignment is Exchange) {
      if (!(await loadSettings(db)).hasSecondCurrency) {
        throw DomainError.moduleDisabled(Module.secondCurrency);
      }

      if (command.amount == null || command.otherAmount == null) {
        throw const DomainError(DomainErrorCode.exchangeNeedsBothAmounts);
      }
    }

    final sides = await _findSides(db, id, command.otherSideId);
    final old = sides[id]!;
    final accountId = command.accountId ?? old.accountId;
    final isMoved = accountId != old.accountId;
    final was = await _amountOf(db, old);
    final amount = command.amount ?? was;
    await _checkAccount(db, accountId, amount, mayBeArchived: !isMoved);
    final other = assignment is Exchange
        ? await _otherOfExchange(db, command, sides[command.otherSideId]!)
        : null;

    if (other == null &&
        (command.otherAmount != null || command.otherAccountId != null)) {
      throw DomainError.invalidPayload('payload.otherAmount');
    }

    if (amount.minor == 0) throw const DomainError(DomainErrorCode.zeroAmount);

    // The rest is only of an expense, or only of an inflow.
    if (amount.isNegative != was.isNegative &&
        (old.isInTransfer ||
            (assignment ?? await AssignmentService.waitingPurpose(db, id))
                is! Everyday?)) {
      throw DomainError.invalidPayload('payload.amount');
    }

    if (command.time != null && old.occurredAt == null) {
      throw DomainError.invalidPayload('payload.time');
    }

    final zone = TimeZone((await loadFeedUser(db)).timeZone!);
    final isOtherAmount = amount != was;
    // The sides can be of different days.
    final isOtherTime = sides.values.any(
      (side) =>
          _whenOf(command, side, zone) !=
          (at: side.occurredAt, on: side.occurredOn),
    );
    if (!isMoved &&
        !isOtherAmount &&
        !isOtherTime &&
        !(other?.isChanged ?? false)) {
      return null;
    }

    // The bank says what a hold is. An unknown one is what its balance says, only
    // a purpose can be of another part of it.
    final isPlain = !old.isInTransfer && AssignmentService.isPlain(assignment);
    bool isFixed(StoredTransaction side) =>
        side.isHold ||
        side.kind == 'discrepancy' &&
            (isMoved || isOtherTime || side.isMerged || isPlain);

    if (sides.values.any(isFixed)) {
      throw DomainError.invalidPayload('payload.transactionId');
    }

    if (isMoved && !await _assignments.canMove(db, id, accountId)) {
      throw DomainError.invalidPayload('payload.accountId');
    }

    if (assignment case Payout(:final payoutId)) {
      if (isMoved || isOtherTime) {
        throw const DomainError(DomainErrorCode.payoutLinked);
      }

      await _correctPayout(db, payoutId, amount, command);
    }

    for (final MapEntry(key: side, value: transaction) in sides.entries) {
      final next = side == id
          ? (accountId: accountId, amount: isOtherAmount ? amount : null)
          : (
              accountId: other?.accountId ?? transaction.accountId,
              amount: other != null
                  ? other.amount
                  : isOtherAmount
                  ? Money(-amount.minor, amount.currency)
                  : null,
            );

      for (final record in [side, ...await findMerged(db, side)]) {
        await _rewrite(
          db,
          record,
          accountId: next.accountId,
          amount: next.amount,
          whenOf: isOtherTime ? (was) => _whenOf(command, was, zone) : null,
        );
      }
    }

    await _assignments.follow(db, id, amount: isOtherAmount ? amount : null);

    for (final side in sides.keys) {
      await _ingestor.release(db, side);
    }

    await _ingestor.compareAgain(db, id);

    return null;
  }

  /// What the other side [old] of an exchange becomes, whose amounts are both
  /// said again. The new amount is null when that is the old one.
  Future<({String accountId, Money? amount, bool isChanged})> _otherOfExchange(
    ScopedDb db,
    EditTransaction command,
    StoredTransaction old,
  ) async {
    final amount = command.otherAmount!;
    final accountId = command.otherAccountId ?? old.accountId;
    final isMoved = accountId != old.accountId;
    final role = await _checkAccount(
      db,
      accountId,
      amount,
      field: 'payload.otherAmount',
      mayBeArchived: !isMoved,
    );
    final was = await _amountOf(db, old);

    if (amount.minor == 0) throw const DomainError(DomainErrorCode.zeroAmount);

    if (amount.isNegative != was.isNegative) {
      throw DomainError.invalidPayload('payload.otherAmount');
    }

    if (role.name != (await findAccount(db, old.accountId))!.currencyRole) {
      throw DomainError.invalidPayload('payload.otherAccountId');
    }

    if (isMoved && old.kind == 'discrepancy') {
      throw DomainError.invalidPayload('payload.transactionId');
    }

    return (
      accountId: accountId,
      amount: amount == was ? null : amount,
      isChanged: isMoved || amount != was,
    );
  }

  /// The amount of the payout that opened the period is the one of its inflow
  /// (UC-9).
  Future<void> _correctPayout(
    ScopedDb db,
    String payoutId,
    Money amount,
    EditTransaction command,
  ) async {
    final state = (await StateLoader.load(db))!;
    final payout = state.payouts.firstWhere((payout) => payout.id == payoutId);

    if (state.openPeriod?.payoutId != payoutId) {
      throw const DomainError(DomainErrorCode.closedPeriodsNotRewritten);
    }

    if (command.reason == null) {
      throw const DomainError(DomainErrorCode.reasonRequired);
    }

    await updatePayout(
      db,
      payoutId,
      was: payout.amount,
      amount: amount,
      transactionId: command.transactionId,
      reason: command.reason,
      at: _clock.now(),
    );
  }

  /// Writes what is new of the record [id] with its history.
  Future<void> _rewrite(
    ScopedDb db,
    String id, {
    required String accountId,
    required Money? amount,
    required _When Function(StoredTransaction was)? whenOf,
  }) async {
    final old = (await findTransaction(db, id))!;
    final when = whenOf == null
        ? (at: old.occurredAt, on: old.occurredOn)
        : await _notLater(db, whenOf(old));
    final was = await _amountOf(db, old);
    final changes = [
      if (amount != null && amount != was)
        ('amount', was.toJson(), amount.toJson()),
      if (when.at != old.occurredAt)
        (
          'occurredAt',
          old.occurredAt?.toIso8601String(),
          when.at?.toIso8601String(),
        )
      else if (when.on != old.occurredOn)
        ('occurredOn', '${old.occurredOn}', '${when.on}'),
      if (accountId != old.accountId) ('accountId', old.accountId, accountId),
    ];

    await updateTransaction(
      db,
      id,
      accountId: accountId,
      amount: amount?.minor,
      occurredAt: when.at,
      occurredOn: when.on,
    );

    for (final (field, was, became) in changes) {
      await _remember(db, id, field, was, became);
    }

    if (accountId != old.accountId) await insertUnseenAfterMove(db, id);
  }

  Future<Object?> _deleteTransaction(
    ScopedDb db,
    DeleteTransaction command,
  ) async {
    final DeleteTransaction(transactionId: id, :otherSideId) = command;
    final sides = await _findSides(db, id, otherSideId);

    if (await findAssignment(db, id) is Payout) {
      throw const DomainError(DomainErrorCode.payoutLinked);
    }

    if (sides.length == 2 && sides.values.any((side) => side.isHold)) {
      if (sides[id]!.isInTransfer) {
        await _assignments.leaveTransfer(db, id);
      } else {
        await _assignments.remove(db, id, isHold: sides[id]!.isHold);
      }

      sides.removeWhere((side, _) => side != id);
    } else {
      await _assignments.remove(db, id, isHold: sides[id]!.isHold);
    }

    for (final MapEntry(key: side, value: transaction) in sides.entries) {
      if (transaction.isHold) {
        for (final record in [side, ...await findHoldsOf(db, side)]) {
          await cancelHold(db, record);
        }
      } else {
        for (final record in [side, ...await findMerged(db, side)]) {
          await deleteTransaction(db, record, at: _clock.now());
          await _remember(db, record, 'deleted', false, true);
        }
      }

      await resolveReviewItems(db, side);
    }

    for (final MapEntry(key: side, value: transaction) in sides.entries) {
      await _ingestor.release(db, side, isGone: !transaction.isHold);
    }

    return null;
  }

  /// The transaction [id] and the other side of its transfer or exchange, which
  /// can be corrected and deleted.
  Future<Map<String, StoredTransaction>> _findSides(
    ScopedDb db,
    String id,
    String? otherSideId,
  ) async {
    final transfer = await findTransferOf(db, id);
    final assignment = await findAssignment(db, id);
    final exchange = assignment is Exchange
        ? await findExchange(db, assignment.exchangeId)
        : null;
    final sides = <String, StoredTransaction>{};

    for (final side
        in transfer?.sides ??
            (exchange == null ? [id] : [?exchange.fromId, ?exchange.toId])) {
      final transaction = await findTransaction(db, side);

      if (transaction == null || !transaction.isPosted && !transaction.isHold) {
        throw const DomainError(DomainErrorCode.notFound);
      }

      sides[side] = transaction;
    }

    if (await findMergedInto(db, id) != null ||
        assignment is! Payout && !AssignmentService.canChange(assignment)) {
      throw DomainError.invalidPayload('payload.transactionId');
    }

    // The user has to know about both: they can be joined without the user.
    if (sides.keys.where((side) => side != id).firstOrNull != otherSideId) {
      throw DomainError.invalidPayload('payload.otherSideId');
    }

    return sides;
  }

  Future<Money> _amountOf(ScopedDb db, StoredTransaction transaction) async {
    final account = (await findAccount(db, transaction.accountId))!;
    final role = CurrencyRole.values.byName(account.currencyRole);

    return Money(
      transaction.amount,
      currencies[accountCurrency(await loadSettings(db), role)]!,
    );
  }

  /// When [was] was made, with the date and the time of [command]. A line of a
  /// statement can have only a day.
  _When _whenOf(EditTransaction command, StoredTransaction was, TimeZone zone) {
    final occurredAt = was.occurredAt;
    if (occurredAt == null) {
      return (at: null, on: command.date ?? was.occurredOn);
    }

    final at = _momentOf(command, occurredAt, zone);

    return (at: at, on: at == occurredAt ? was.occurredOn : zone.dateOf(at));
  }

  /// A later time of today is now, as when it was entered.
  Future<_When> _notLater(ScopedDb db, _When when) async {
    final now = _clock.now();
    final today = TimeZone((await loadFeedUser(db)).timeZone!).dateOf(now);

    if (when.at case final at?) {
      await _checkMoment(db, at, 'payload.date');

      return at.isAfter(now) ? (at: now, on: today) : when;
    }

    if (when.on.compareTo(today) > 0) {
      throw const DomainError(DomainErrorCode.futureDate);
    }

    return when;
  }

  /// [was] with the date and the time of [command]. The seconds stay while the
  /// time does.
  DateTime _momentOf(EditTransaction command, DateTime was, TimeZone zone) {
    final clock = zone.clockAt(was);
    final date = command.date ?? LocalDate(clock.year, clock.month, clock.day);
    final time = command.time ?? (hour: clock.hour, minute: clock.minute);
    final isSameTime = time == (hour: clock.hour, minute: clock.minute);
    if (isSameTime && date == zone.dateOf(was)) return was;

    final midnight = DateTime.utc(date.year, date.month, date.day);
    final sinceMidnight = isSameTime
        ? clock.difference(DateTime.utc(clock.year, clock.month, clock.day))
        : Duration(hours: time.hour, minutes: time.minute);

    return zone.momentOf(midnight.add(sinceMidnight));
  }

  Future<void> _remember(
    ScopedDb db,
    String transactionId,
    String field,
    Object? was,
    Object? became,
  ) => insertTransactionHistory(
    db,
    id: _random.uuid(),
    transactionId: transactionId,
    at: _clock.now(),
    field: field,
    was: was,
    became: became,
  );

  Future<Object?> _recordBalance(ScopedDb db, RecordBalance command) async {
    final role = await _checkAccount(db, command.accountId, command.amount);
    await _checkMoment(db, command.at, 'payload.at');

    await _ingestor.recordSnapshot(
      db,
      IncomingSnapshot(
        accountId: command.accountId,
        currencyRole: role,
        amount: command.amount,
        kind: command.kind,
        at: command.at,
        source: BalanceSource.manual,
      ),
    );

    return null;
  }

  Future<Object?> _recordNotification(
    ScopedDb db,
    RecordNotification command,
  ) async {
    final RecordNotification(:sourceRef, :package, :postedAt, :parsed) =
        command;
    // Sent again, also by a re-run with another template.
    if (await findTransactionBySource(db, sourceRef) != null) return null;

    final device = await findDevice(db);
    final source = await findSource(db, device, package);
    // The user has removed the app since.
    if (source == null) return null;

    final item = await findUnrecognized(db, sourceRef);
    if (item?.status == 'dismissed') return null;

    final now = _clock.now();
    final at = postedAt.isAfter(now) ? now : postedAt;

    if (item == null) await touchSource(db, source.id, at: at);

    final account = source.account;

    if (account == null ||
        parsed == null ||
        !await _canTake(db, account.role, parsed)) {
      await saveUnrecognized(
        db,
        newId: _random.uuid(),
        reason: account == null ? 'unbound' : 'notParsed',
        package: package,
        device: device,
        sourceRef: sourceRef,
        postedAt: at,
      );

      return null;
    }

    if ((await loadFeedUser(db)).timeZone == null) {
      throw DomainError.invalidPayload('payload.postedAt');
    }

    if (item?.status == 'waiting') await setResolved(db, item!.id);

    final id = await _ingestor.recordTransaction(
      db,
      Incoming(
        accountId: account.id,
        currencyRole: account.role,
        amount: parsed.amount,
        occurredAt: postedAt,
        source: BalanceSource.notification,
        sourceRef: sourceRef,
        notificationKey: command.notificationKey,
        merchant: parsed.merchant,
        isHold: parsed.isHold,
        deviceId: device.id,
        enteredId: item?.enteredId,
      ),
    );

    if (parsed.balance case final balance?) {
      await _ingestor.recordSnapshot(
        db,
        IncomingSnapshot(
          accountId: account.id,
          currencyRole: account.role,
          amount: balance,
          kind: parsed.balanceKind,
          at: postedAt,
          source: BalanceSource.notification,
          transactionId: id,
        ),
      );
    }

    return null;
  }

  /// What [request] does with each line.
  Future<ImportPreview> previewImport(
    ScopedDb db,
    ImportRequest request,
  ) async {
    final (:role, timeZone: _, :total) = await _checkImport(db, request);
    final importedAt = await findImportedAt(db, request.fileHash);
    final lines = importedAt == null
        ? await _import(db, request, role)
        : [
            for (final _ in request.lines)
              (status: ImportLineStatus.known, isForReview: false),
          ];

    return ImportPreview(
      lines: [
        for (final (i, (:status, :isForReview)) in lines.indexed)
          (
            lineNo: request.lines[i].lineNo,
            status: status,
            isForReview: isForReview,
          ),
      ],
      total: total,
      alreadyImportedAt: importedAt,
    );
  }

  Future<Object?> _importStatement(ScopedDb db, ImportRequest request) async {
    final (:role, :timeZone, total: _) = await _checkImport(db, request);

    if (await findImportedAt(db, request.fileHash) case final at?) {
      throw DomainError(DomainErrorCode.fileAlreadyImported, {
        'date': '${timeZone.dateOf(at)}',
      });
    }

    await _import(db, request, role);

    return null;
  }

  Future<List<ImportedLine>> _import(
    ScopedDb db,
    ImportRequest request,
    CurrencyRole role,
  ) async {
    final id = _random.uuid();
    await insertImport(db, id, request, at: _clock.now());

    return _ingestor.recordStatement(
      db,
      IncomingStatement(
        importId: id,
        accountId: request.accountId,
        currencyRole: role,
        lines: request.lines,
        balance: request.balance,
      ),
    );
  }

  /// The account and the template are those of the user, and every amount and
  /// day of the statement is possible, also the sum of the lines.
  Future<({CurrencyRole role, TimeZone timeZone, Money total})> _checkImport(
    ScopedDb db,
    ImportRequest request,
  ) async {
    final ImportRequest(:accountId, :lines, :balance, :templateId) = request;
    final role = await _checkActive(db, accountId);

    if (!await hasTemplate(db, templateId, kind: 'statement')) {
      throw const DomainError(DomainErrorCode.notFound);
    }

    final currency = accountCurrency(await loadSettings(db), role);

    for (final (place, amount) in [
      if (balance != null) ('balance', balance.amount),
      for (final (i, line) in lines.indexed) ('lines[$i]', line.amount),
    ]) {
      if (amount.currency.code != currency) {
        throw DomainError.invalidPayload('payload.$place.amount');
      }
    }

    if (lines.any((line) => line.amount.minor == 0)) {
      throw const DomainError(DomainErrorCode.zeroAmount);
    }

    final total = lines.fold(
      BigInt.zero,
      (sum, line) => sum + BigInt.from(line.amount.minor),
    );

    if (total.abs() > BigInt.from(maxAmountMinor)) {
      throw DomainError.invalidPayload('payload.lines');
    }

    final name = (await loadFeedUser(db)).timeZone;
    if (name == null) throw DomainError.invalidPayload('payload.period');

    final timeZone = TimeZone(name);
    final today = timeZone.dateOf(_clock.now());

    if ([
      ?balance?.date,
      for (final ImportLine(:occurredOn, :occurredAt) in lines) ...[
        occurredOn,
        if (occurredAt != null) timeZone.dateOf(occurredAt),
      ],
    ].any((date) => date.compareTo(today) > 0)) {
      throw const DomainError(DomainErrorCode.futureDate);
    }

    return (
      role: role,
      timeZone: timeZone,
      total: Money(total.toInt(), currencies[currency]!),
    );
  }

  /// A wrong template or a payment in another currency: an account has only its
  /// own.
  Future<bool> _canTake(
    ScopedDb db,
    CurrencyRole role,
    ParsedNotification parsed,
  ) async {
    final settings = await loadSettings(db);
    // Also while the module of the second one is off: nothing is lost (UC-24).
    final currency = switch (role) {
      CurrencyRole.primary => settings.primaryCurrency,
      CurrencyRole.second => settings.secondCurrency,
    };

    return parsed.amount.minor != 0 &&
        [
          parsed.amount,
          ?parsed.balance,
        ].every((money) => money.currency.code == currency);
  }

  /// The account takes entries, or [mayBeArchived], and [amount] is in its
  /// currency.
  Future<CurrencyRole> _checkAccount(
    ScopedDb db,
    String accountId,
    Money amount, {
    String field = 'payload.amount',
    bool mayBeArchived = false,
  }) async {
    final role = await _checkActive(
      db,
      accountId,
      mayBeArchived: mayBeArchived,
    );
    final currency = accountCurrency(await loadSettings(db), role);

    if (amount.currency.code != currency) {
      throw DomainError.invalidPayload(field);
    }

    return role;
  }

  Future<CurrencyRole> _checkActive(
    ScopedDb db,
    String accountId, {
    bool mayBeArchived = false,
  }) async {
    final account = await findAccount(db, accountId);

    if (account == null || !account.isActive && !mayBeArchived) {
      throw const DomainError(DomainErrorCode.notFound);
    }

    return CurrencyRole.values.byName(account.currencyRole);
  }

  /// [moment] is not later than today in the calendar of the user. The clock of a
  /// phone can be a little ahead, also over midnight.
  Future<void> _checkMoment(ScopedDb db, DateTime moment, String field) async {
    final timeZone = (await loadFeedUser(db)).timeZone;
    if (timeZone == null) throw DomainError.invalidPayload(field);

    final now = _clock.now();
    if (!moment.isAfter(now.add(maxClockSkew))) return;

    final zone = TimeZone(timeZone);

    if (zone.dateOf(moment).compareTo(zone.dateOf(now)) > 0) {
      throw const DomainError(DomainErrorCode.futureDate);
    }
  }
}
