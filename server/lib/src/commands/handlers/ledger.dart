import 'package:vektor_core/vektor_core.dart';

import '../../engine/time_zone.dart';
import '../../ledger/assignment_service.dart';
import '../../ledger/ingestor.dart';
import '../../limits.dart';
import '../../store/account_store.dart';
import '../../store/import_store.dart';
import '../../store/ledger_store.dart';
import '../../store/notification_source_store.dart';
import '../../store/scoped_db.dart';
import '../../store/settings_store.dart';
import '../../store/state_store.dart';
import '../../store/template_store.dart';
import '../account_currency.dart';
import '../command_handler.dart';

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
    final old = await _findCorrectable(db, id);
    final accountId = command.accountId ?? old.accountId;
    final was = await _amountOf(db, old);
    final amount = command.amount ?? was;
    await _checkAccount(
      db,
      accountId,
      amount,
      mayBeArchived: accountId == old.accountId,
    );

    if (amount.minor == 0) throw const DomainError(DomainErrorCode.zeroAmount);

    // "Other large" is only of an expense, "other income" of an inflow.
    if (amount.isNegative != was.isNegative) {
      final purpose = await findAssignment(db, id);

      if (purpose is LargeOther || purpose is OtherIncome) {
        throw DomainError.invalidPayload('payload.amount');
      }
    }

    final zone = TimeZone((await loadFeedUser(db)).timeZone!);
    final wasAt = old.occurredAt!;
    var at = _momentOf(command, wasAt, zone);

    if (at != wasAt) {
      await _checkMoment(db, at, 'payload.date');
      // As when it was entered.
      final now = _clock.now();
      if (at.isAfter(now)) at = now;
    }

    final changes = [
      if (amount != was) ('amount', was.toJson(), amount.toJson()),
      if (at != wasAt)
        ('occurredAt', wasAt.toIso8601String(), at.toIso8601String()),
      if (accountId != old.accountId) ('accountId', old.accountId, accountId),
    ];
    if (changes.isEmpty) return null;

    await updateTransaction(
      db,
      id,
      accountId: accountId,
      amount: amount.minor,
      occurredAt: at,
      occurredOn: '${zone.dateOf(at)}',
    );

    for (final (field, was, became) in changes) {
      await _remember(db, id, field, was, became);
    }

    if (accountId != old.accountId) await insertUnseenAfterMove(db, id);

    await _ingestor.release(db, id);

    return null;
  }

  Future<Object?> _deleteTransaction(
    ScopedDb db,
    DeleteTransaction command,
  ) async {
    final DeleteTransaction(transactionId: id, :otherSideId) = command;
    final transfer = await findTransferOf(db, id);

    if (transfer == null) {
      await _findCorrectable(db, id);
    } else {
      for (final side in transfer.sides) {
        await _checkSide(db, side);
      }
    }

    // The user has to know about both: they can be joined without the user.
    if (transfer?.sides.where((side) => side != id).firstOrNull !=
        otherSideId) {
      throw DomainError.invalidPayload('payload.otherSideId');
    }

    await _assignments.undoSavings(db, id);

    for (final side in transfer?.sides ?? [id]) {
      await deleteTransaction(db, side, at: _clock.now());
      await _remember(db, side, 'deleted', false, true);
      await resolveReviewItems(db, side);
    }

    for (final side in transfer?.sides ?? [id]) {
      await _ingestor.release(db, side, isGone: true);
    }

    return null;
  }

  /// A side of a transfer that can be deleted: as [_findCorrectable], whatever
  /// the transfer was for.
  Future<void> _checkSide(ScopedDb db, String id) async {
    final transaction = await findTransaction(db, id);
    if (transaction == null) throw const DomainError(DomainErrorCode.notFound);

    if (!_isEnteredByHand(transaction) || transaction.isMerged) {
      throw DomainError.invalidPayload('payload.transactionId');
    }
  }

  static bool _isEnteredByHand(StoredTransaction transaction) =>
      transaction.isManual &&
      transaction.isPosted &&
      transaction.kind != 'discrepancy';

  /// Entered by hand, on its own, and everyday, waiting, "other large" or "other
  /// income": the others change more than a balance.
  Future<StoredTransaction> _findCorrectable(ScopedDb db, String id) async {
    final transaction = await findTransaction(db, id);
    if (transaction == null) throw const DomainError(DomainErrorCode.notFound);

    final isPlain = switch (transaction.assignment) {
      null => true,
      final json => switch (Assignment.fromJson(json)) {
        Everyday() || LargeOther() || OtherIncome() => true,
        Payout() => throw const DomainError(DomainErrorCode.payoutLinked),
        _ => false,
      },
    };

    if (!_isEnteredByHand(transaction) ||
        transaction.isMerged ||
        transaction.isInTransfer ||
        !isPlain) {
      throw DomainError.invalidPayload('payload.transactionId');
    }

    return transaction;
  }

  Future<Money> _amountOf(ScopedDb db, StoredTransaction transaction) async {
    final account = (await findAccount(db, transaction.accountId))!;
    final role = CurrencyRole.values.byName(account.currencyRole);

    return Money(
      transaction.amount,
      currencies[accountCurrency(await loadSettings(db), role)]!,
    );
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
    final currency = accountCurrency(await loadSettings(db), role);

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
    bool mayBeArchived = false,
  }) async {
    final role = await _checkActive(
      db,
      accountId,
      mayBeArchived: mayBeArchived,
    );
    final currency = accountCurrency(await loadSettings(db), role);

    if (amount.currency.code != currency) {
      throw DomainError.invalidPayload('payload.amount');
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
