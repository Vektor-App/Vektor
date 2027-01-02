import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart';
import 'package:vektor_core/vektor_core.dart';
import 'package:vektor_sync/vektor_sync.dart';

import 'open_native.dart'
    if (dart.library.js_interop) 'open_web.dart'
    as storage;
import 'original_notification.dart';
import 'server_url.dart';
import 'time_zone.dart';

part 'local_db.g.dart';

/// Rows of one entity as the server has sent them, so an app update can read
/// what this version cannot (design §4.3).
abstract class ReplicaTable extends Table {
  TextColumn get id => text()();
  TextColumn get json => text()();

  @override
  Set<Column> get primaryKey => {id};
}

class ReplicaRow {
  const ReplicaRow({required this.id, required this.json});

  final String id;
  final String json;
}

@UseRowClass(ReplicaRow)
class Users extends ReplicaTable {}

@UseRowClass(ReplicaRow)
class Sessions extends ReplicaTable {}

@UseRowClass(ReplicaRow)
class Accounts extends ReplicaTable {}

@UseRowClass(ReplicaRow)
class PlanItems extends ReplicaTable {}

@UseRowClass(ReplicaRow)
class PlanVersions extends ReplicaTable {}

@UseRowClass(ReplicaRow)
class Transactions extends ReplicaTable {}

@UseRowClass(ReplicaRow)
class TransactionHistory extends ReplicaTable {}

@UseRowClass(ReplicaRow)
class Periods extends ReplicaTable {}

@UseRowClass(ReplicaRow)
class Payouts extends ReplicaTable {}

@UseRowClass(ReplicaRow)
class ItemMarks extends ReplicaTable {}

@UseRowClass(ReplicaRow)
class Deviations extends ReplicaTable {}

@UseRowClass(ReplicaRow)
class ReserveEntries extends ReplicaTable {}

@UseRowClass(ReplicaRow)
class Transfers extends ReplicaTable {}

@UseRowClass(ReplicaRow)
class SavingsEvents extends ReplicaTable {}

@UseRowClass(ReplicaRow)
class TransferRules extends ReplicaTable {}

@UseRowClass(ReplicaRow)
class ReviewItems extends ReplicaTable {}

@UseRowClass(ReplicaRow)
class Templates extends ReplicaTable {}

@UseRowClass(ReplicaRow)
class NotificationSources extends ReplicaTable {}

@UseRowClass(ReplicaRow)
class Imports extends ReplicaTable {}

@UseRowClass(ReplicaRow)
class Counterparties extends ReplicaTable {}

@UseRowClass(ReplicaRow)
class DebtRecords extends ReplicaTable {}

@UseRowClass(ReplicaRow)
class Exchanges extends ReplicaTable {}

@UseRowClass(ReplicaRow)
class Pairs extends ReplicaTable {}

@UseRowClass(ReplicaRow)
class SharedExpenses extends ReplicaTable {}

@UseRowClass(ReplicaRow)
class Settlements extends ReplicaTable {}

@UseRowClass(ReplicaRow)
class SharedHistory extends ReplicaTable {}

@UseRowClass(ReplicaRow)
class Scenarios extends ReplicaTable {}

/// At most one row: the last feed of the server.
@DataClassName('FeedRow')
class FeedCache extends Table {
  IntColumn get id => integer().withDefault(const Constant(1))();
  TextColumn get json => text()();

  @override
  Set<Column> get primaryKey => {id};
}

/// At most one row: where the replica ends.
@DataClassName('SyncStateRow')
class SyncState extends Table {
  IntColumn get id => integer().withDefault(const Constant(1))();
  IntColumn get rev => integer()();

  /// ISO 8601: the date type of drift has no fractions of a second.
  TextColumn get lastSyncAt => text().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

/// At most one row: the user whose data this is. The database is found by the
/// login, which somebody else can get after a user was deleted.
class DataOwner extends Table {
  IntColumn get id => integer().withDefault(const Constant(1))();
  TextColumn get userId => text()();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('OutboxRow')
class Outbox extends Table {
  /// The order of creation.
  IntColumn get seq => integer().autoIncrement()();
  TextColumn get commandId => text().unique()();
  TextColumn get command => text()();

  /// `{code, params}` of the refusal. Such an entry is not sent again.
  TextColumn get failure => text().nullable()();

  /// The rev at which the server has applied it. Such an entry is not sent
  /// again and stays until the replica has this rev.
  IntColumn get sentRev => integer().nullable()();
}

/// At most one row: what the next entry starts with.
class LastAccount extends Table {
  IntColumn get id => integer().withDefault(const Constant(1))();
  TextColumn get accountId => text()();

  @override
  Set<Column> get primaryKey => {id};
}

/// The texts that the user has tried a template on, in the order in which they
/// were added. They stay on this device: they have names and amounts.
@DataClassName('TemplateSampleRow')
class TemplateSamples extends Table {
  TextColumn get templateId => text()();
  TextColumn get sample => text().named('text')();

  @override
  Set<Column> get primaryKey => {templateId, sample};
}

/// See [OriginalNotification].
@DataClassName('OriginalNotificationRow')
class OriginalNotifications extends Table {
  TextColumn get id => text()();
  TextColumn get package => text()();
  TextColumn get key => text()();
  TextColumn get textHash => text()();
  TextColumn get original => text().named('text')();

  /// In milliseconds. As the bank has set it, so that a repeated one is found.
  IntColumn get postedAt => integer()();

  /// When it was saved: nothing is later than this, whatever the bank says.
  IntColumn get receivedAt => integer()();
  TextColumn get parseStatus => textEnum<ParseStatus>()();

  /// Null in a row of before it was written down.
  BoolColumn get isSummary => boolean().nullable()();

  @override
  Set<Column> get primaryKey => {id};

  @override
  List<Set<Column>> get uniqueKeys => [
    {package, key, textHash, postedAt},
  ];
}

/// The notifications whose texts were not kept: there was a one-time code in
/// them, or the words of the template that skip one. Nothing of a text is here,
/// a repeated one is found by its key and time.
@DataClassName('DroppedNotificationRow')
class DroppedNotifications extends Table {
  TextColumn get package => text()();
  TextColumn get keyHash => text()();

  /// In milliseconds, as in [OriginalNotifications].
  IntColumn get postedAt => integer()();

  /// Of the user.
  TextColumn get day => text()();

  @override
  Set<Column> get primaryKey => {package, keyHash, postedAt};
}

enum ParseStatus { recognized, unrecognized }

/// The last feed of the server as JSON, and the commands of this device that it
/// does not have yet, in the order of their creation. With them come the rows of
/// the replica that say what they change: the apps that are read, the
/// transactions of the same notifications and what waits as a possible duplicate.
typedef CachedFeed = ({
  Map<String, Object?>? feed,
  List<Command> unsent,
  List<Map<String, Object?>> sources,
  List<Map<String, Object?>> recorded,
  List<Map<String, Object?>> undecided,
});

typedef _SyncPoint = ({int rev, DateTime? lastSyncAt});

const _start = (rev: 0, lastSyncAt: null);

/// The replica and the outbox of one user on one server.
@DriftDatabase(
  tables: [
    Users,
    Sessions,
    Accounts,
    PlanItems,
    PlanVersions,
    Transactions,
    TransactionHistory,
    Periods,
    Payouts,
    ItemMarks,
    Deviations,
    ReserveEntries,
    Transfers,
    SavingsEvents,
    TransferRules,
    ReviewItems,
    Templates,
    NotificationSources,
    Imports,
    Counterparties,
    DebtRecords,
    Exchanges,
    Pairs,
    SharedExpenses,
    Settlements,
    SharedHistory,
    Scenarios,
    FeedCache,
    SyncState,
    DataOwner,
    Outbox,
    LastAccount,
    TemplateSamples,
    OriginalNotifications,
    DroppedNotifications,
  ],
)
class LocalDb extends _$LocalDb implements ReplicaStore {
  /// [load] must be called before anything else.
  LocalDb(super.e, this._clock, {this._deleteFile});

  static Future<LocalDb> open(
    ServerUrl serverUrl,
    String login,
    Clock clock,
  ) async {
    final (executor, delete) = await storage.openDatabase(
      _name(serverUrl, login),
    );
    final db = LocalDb(executor, clock, deleteFile: delete);

    try {
      await db.load();
    } on Object {
      await db.close();
      rethrow;
    }

    return db;
  }

  /// Throws `NoStorage` in a browser that keeps no data.
  static Future<void> checkStorage() => storage.checkStorage();

  /// Deletes the data of a user that cannot be opened.
  static Future<void> deleteUnopened(ServerUrl serverUrl, String login) =>
      storage.deleteDatabase(_name(serverUrl, login));

  static String _name(ServerUrl serverUrl, String login) =>
      '${sha256.convert(utf8.encode('${serverUrl.uri}\n$login'))}';

  final Clock _clock;

  /// Null where the file cannot be deleted.
  final Future<void> Function()? _deleteFile;

  /// By the name of the entity. A new table raises [schemaVersion].
  late final _replica = {
    for (final table in <TableInfo<ReplicaTable, ReplicaRow>>[
      users,
      sessions,
      accounts,
      planItems,
      planVersions,
      transactions,
      transactionHistory,
      periods,
      payouts,
      itemMarks,
      deviations,
      reserveEntries,
      transfers,
      savingsEvents,
      transferRules,
      reviewItems,
      templates,
      notificationSources,
      imports,
      counterparties,
      debtRecords,
      exchanges,
      pairs,
      sharedExpenses,
      settlements,
      sharedHistory,
      scenarios,
    ])
      table.actualTableName: table,
  };

  /// What this instance knows. Another tab can have moved the database on or
  /// emptied it since: [applyBatch] compares.
  _SyncPoint _syncPoint = _start;

  /// The moment of an original notification.
  static const _postedAt = CustomExpression<int>('MIN(posted_at, received_at)');

  Future<void>? _wiping;
  var _isEmptied = false;

  @override
  int get schemaVersion => 23;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    // A deleted text is not left in the free pages of the file.
    beforeOpen: (_) => customStatement('PRAGMA secure_delete = ON'),
    // The next sync loads the replica again. Until then the old one and its feed
    // are shown. `createAll` does not touch a table that is there; those of the
    // replica never change, another one is migrated here.
    onUpgrade: (m, from, to) => transaction(() async {
      await m.createAll();
      if (from == 13) await m.deleteTable('dropped_texts');
      // An older version of the app can have kept the column.
      if (!await _hasSummaries()) {
        await m.addColumn(
          originalNotifications,
          originalNotifications.isSummary,
        );
      }
      if (from < 3) {
        await m.alterTable(
          TableMigration(outbox, newColumns: [outbox.sentRev]),
        );
      }
      await update(syncState).write(const SyncStateCompanion(rev: Value(0)));
    }),
  );

  Future<bool> _hasSummaries() async {
    final columns = await customSelect(
      "SELECT 1 FROM pragma_table_info('original_notifications') "
      "WHERE name = 'is_summary'",
    ).get();

    return columns.isNotEmpty;
  }

  static const _hasUnsent = 'EXISTS (SELECT 1 FROM outbox)';

  /// Of the JSON in [column]. Null in a row that is broken: SQLite would refuse
  /// the whole query.
  static String _in(String column, String path) =>
      "CASE WHEN json_valid($column) THEN json_extract($column, '\$.$path') END";

  static String _ofUnsent(String path) =>
      "SELECT ${_in('command', 'payload.$path')} FROM outbox";

  /// One query, so a record that was sent and answered is never in both or in
  /// none of them. While its answer is lost it can be in both.
  late final Stream<CachedFeed> _feed =
      customSelect(
        'SELECT 0 AS seq, json FROM feed_cache UNION ALL '
        'SELECT seq, command FROM outbox WHERE failure IS NULL UNION ALL '
        'SELECT -1, json FROM notification_sources WHERE $_hasUnsent UNION ALL '
        'SELECT -2, json FROM transactions WHERE $_hasUnsent '
        "AND ${_in('json', 'notification_key')} "
        "IN (${_ofUnsent('notificationKey')}) "
        "AND (${_in('json', 'amount')} IN (${_ofUnsent('parsed.amount.minor')}) "
        "OR ${_in('json', 'source_ref')} IN (${_ofUnsent('sourceRef')})) "
        'UNION ALL '
        'SELECT -3, json FROM review_items WHERE $_hasUnsent '
        "AND ${_in('json', 'kind')} = 'duplicate' "
        "AND ${_in('json', 'status')} = 'waiting' ORDER BY seq",
        readsFrom: {
          feedCache,
          outbox,
          notificationSources,
          transactions,
          reviewItems,
        },
      ).watch().map((rows) {
        Map<String, Object?>? feed;
        final unsent = <Command>[];
        final sources = <Map<String, Object?>>[];
        final recorded = <Map<String, Object?>>[];
        final undecided = <Map<String, Object?>>[];

        for (final row in rows) {
          final json = row.read<String>('json');

          switch (row.read<int>('seq')) {
            case -3:
              undecided.add(_decode(json));
            case -2:
              recorded.add(_decode(json));
            case -1:
              if (_tryRead(() => _decode(json)) case final source?) {
                sources.add(source);
              }
            case 0:
              feed = _tryRead(() => _decode(json));
            default:
              if (_readCommand(json) case final command?) unsent.add(command);
          }
        }

        return (
          feed: feed,
          unsent: unsent,
          sources: sources,
          recorded: recorded,
          undecided: undecided,
        );
      });

  Future<void> load() async => _syncPoint = await _readSyncPoint();

  /// Returns false if the data is of another user. Else it is of [userId] from
  /// now on: the owner is not known before the first sign-in, and where an older
  /// version has synced nothing yet.
  Future<bool> claim(String userId) => transaction(() async {
    final saved = await select(dataOwner).getSingleOrNull();
    // An older version has only the row of the user.
    final owners = saved != null
        ? [saved.userId]
        : [for (final user in await select(users).get()) user.id];
    if (owners.isNotEmpty && !owners.contains(userId)) return false;

    await into(dataOwner).insertOnConflictUpdate(
      DataOwnerCompanion.insert(id: const Value(1), userId: userId),
    );

    return true;
  });

  @override
  int get rev => _syncPoint.rev;

  @override
  DateTime? get lastSyncAt => _syncPoint.lastSyncAt;

  @override
  Future<void> applyBatch(SyncBatch batch) async {
    final now = _clock.now();

    _syncPoint = await transaction(() async {
      final saved = await _readSyncPoint();
      // Emptied by another tab after this batch was requested: it is only the
      // end of what is missing now.
      if (saved.rev < rev) return saved;

      // Another tab has applied more than this batch has.
      final isOld = batch.rev < saved.rev;
      final next = (rev: isOld ? saved.rev : batch.rev, lastSyncAt: now);
      await this.batch((statements) {
        if (!isOld) {
          // This is all that the server has.
          if (saved.rev == 0) _replica.values.forEach(statements.deleteAll);

          batch.changes.forEach(_applyTo(statements));
          _saveFeed(statements, batch.feedJson ?? batch.feed?.toJson());
          statements.deleteWhere(
            outbox,
            (row) => row.sentRev.isSmallerOrEqualValue(batch.rev),
          );
          // Before the end of a full load a template can still come.
          if (!batch.hasMore) {
            statements.deleteWhere(
              templateSamples,
              (row) => row.templateId.isNotInQuery(
                selectOnly(templates)..addColumns([templates.id]),
              ),
            );
          }
        }

        statements.insert(
          syncState,
          SyncStateCompanion.insert(
            id: const Value(1),
            rev: next.rev,
            lastSyncAt: Value(now.toIso8601String()),
          ),
          mode: InsertMode.insertOrReplace,
        );
      });

      return next;
    });
  }

  @override
  Future<void> enqueue(Command command) => into(outbox).insert(
    OutboxCompanion.insert(
      commandId: command.id.value,
      command: jsonEncode(CommandCodec.encode(command)),
    ),
    onConflict: DoNothing(target: [outbox.commandId]),
  );

  /// An entry of a newer app version is left out, but stays in the outbox.
  @override
  Future<List<OutboxEntry>> pending() async {
    final rows =
        await (select(outbox)
              ..where((row) => row.failure.isNull() & row.sentRev.isNull())
              ..orderBy([(row) => OrderingTerm(expression: row.seq)]))
            .get();

    return [
      for (final row in rows)
        if (_readCommand(row.command) case final command?) OutboxEntry(command),
    ];
  }

  /// Every record that a sign-out would lose, also a refused one and one that
  /// this version cannot read.
  Future<int> countUnsent() => _unsentCount().getSingle();

  /// The same as a stream. Call it once and keep the stream.
  Stream<int> watchUnsentCount() => _unsentCount().watchSingle();

  Selectable<int> _unsentCount() =>
      outbox.count(where: (row) => row.sentRev.isNull());

  @override
  Future<void> markSent(CommandId id, int rev) => transaction(() async {
    final saved = await _readSyncPoint();
    if (saved.rev >= rev) return _removeFromOutbox(id);

    await (update(outbox)..where((row) => row.commandId.equals(id.value)))
        .write(OutboxCompanion(sentRev: Value(rev)));
  });

  @override
  Future<void> markFailed(CommandId id, DomainError error) =>
      (update(outbox)..where((row) => row.commandId.equals(id.value))).write(
        OutboxCompanion(
          failure: Value(
            jsonEncode({'code': error.code.name, 'params': error.params}),
          ),
        ),
      );

  @override
  Future<void> discard(CommandId id) => _removeFromOutbox(id);

  /// What the server has refused, in the order of creation. Call it once and keep
  /// the stream.
  Stream<List<OutboxEntry>> watchRefused() =>
      (select(outbox)
            ..where((row) => row.failure.isNotNull())
            ..orderBy([(row) => OrderingTerm(expression: row.seq)]))
          .watch()
          .map(
            (rows) => [
              for (final row in rows)
                if (_readCommand(row.command) case final command?)
                  OutboxEntry(
                    command,
                    failure: _tryRead(() => _readFailure(row.failure!)),
                  ),
            ],
          );

  /// Always the same stream. The feed is null before the first one, and when it
  /// cannot be read.
  Stream<CachedFeed> watchFeed() => _feed;

  /// Null before the first entry. Call it once and keep the stream.
  Stream<String?> watchLastAccount() =>
      select(lastAccount).watchSingleOrNull().map((row) => row?.accountId);

  Future<void> saveLastAccount(String accountId) => into(lastAccount)
      .insertOnConflictUpdate(
        LastAccountCompanion.insert(id: const Value(1), accountId: accountId),
      );

  /// Those of the template [templateId], the oldest first.
  Future<List<String>> samplesOf(String templateId) async {
    final rows =
        await (select(templateSamples)
              ..where((row) => row.templateId.equals(templateId))
              ..orderBy([
                (row) => OrderingTerm(expression: templateSamples.rowId),
              ]))
            .get();

    return [for (final row in rows) row.sample];
  }

  Future<void> removeSample(String templateId, String sample) =>
      (delete(templateSamples)..where(
            (row) =>
                row.templateId.equals(templateId) & row.sample.equals(sample),
          ))
          .go();

  /// Instead of those that were there.
  Future<void> saveSamples(String templateId, List<String> samples) =>
      transaction(() async {
        await (delete(
          templateSamples,
        )..where((row) => row.templateId.equals(templateId))).go();
        await batch((statements) {
          statements.insertAll(templateSamples, [
            for (final sample in {...samples})
              TemplateSamplesCompanion.insert(
                templateId: templateId,
                sample: sample,
              ),
          ]);
        });
      });

  Future<bool> hasOriginal({
    required String package,
    required String key,
    required String text,
    required DateTime postedAt,
  }) async {
    final row =
        await (select(originalNotifications)..where(
              (row) =>
                  row.package.equals(package) &
                  row.key.equals(key) &
                  row.textHash.equals(OriginalNotification.hashOf(text)) &
                  row.postedAt.equals(postedAt.millisecondsSinceEpoch),
            ))
            .getSingleOrNull();

    return row != null;
  }

  /// Together with the [command] that sends what was found in it: one without
  /// the other would lose the payment or record it twice.
  Future<void> saveOriginal(OriginalNotification original, Command command) =>
      transaction(() async {
        await into(originalNotifications).insert(
          OriginalNotificationsCompanion.insert(
            id: original.sourceRef,
            package: original.package,
            key: original.key,
            textHash: OriginalNotification.hashOf(original.text),
            original: original.text,
            postedAt: original.postedAt.millisecondsSinceEpoch,
            receivedAt: _clock.now().millisecondsSinceEpoch,
            parseStatus: _statusOf(original.isRecognized),
            isSummary: Value(original.isSummary),
          ),
        );
        await enqueue(command);
      });

  Future<void> markRecognized(String sourceRef) =>
      (update(
        originalNotifications,
      )..where((row) => row.id.equals(sourceRef))).write(
        const OriginalNotificationsCompanion(
          parseStatus: Value(ParseStatus.recognized),
        ),
      );

  /// Those of [from] and later, the last one first. Of one app or of all.
  Stream<List<OriginalNotification>> watchOriginals({
    required DateTime from,
    DateTime? until,
    String? package,
  }) =>
      (select(originalNotifications)
            ..where(
              (row) => Expression.and([
                _postedAt.isBiggerOrEqualValue(from.millisecondsSinceEpoch),
                if (until != null)
                  _postedAt.isSmallerOrEqualValue(until.millisecondsSinceEpoch),
                if (package != null) row.package.equals(package),
              ]),
            )
            ..orderBy([
              (row) => OrderingTerm.desc(_postedAt),
              (row) => OrderingTerm.desc(row.rowId),
            ]))
          .watch()
          .map((rows) => [for (final row in rows) _originalOf(row)]);

  /// Without its text. [day] is of the user.
  Future<void> saveDropped(OriginalNotification notification, LocalDate day) =>
      into(droppedNotifications).insert(
        DroppedNotificationsCompanion.insert(
          package: notification.package,
          keyHash: OriginalNotification.hashOf(notification.key),
          postedAt: notification.postedAt.millisecondsSinceEpoch,
          day: '$day',
        ),
        mode: InsertMode.insertOrIgnore,
      );

  /// By the package, those that [purgeOriginals] has left.
  Stream<Map<String, int>> watchDroppedCounts() {
    final package = droppedNotifications.package;
    final count = countAll();
    final counts = selectOnly(droppedNotifications)
      ..addColumns([package, count])
      ..groupBy([package]);

    return counts.watch().map(
      (rows) => {for (final row in rows) row.read(package)!: row.read(count)!},
    );
  }

  Future<void> deleteOriginal(String sourceRef) => (delete(
    originalNotifications,
  )..where((row) => row.id.equals(sourceRef))).go();

  /// Also what is known of the dropped ones, by the same days. The originals are
  /// those from before [from], and those that a wrong clock has put after
  /// [until]: they would never be old.
  Future<void> purgeOriginals({
    required DateTime from,
    required DateTime until,
  }) async {
    await (delete(originalNotifications)..where(
          (row) => _postedAt
              .isBetweenValues(
                from.millisecondsSinceEpoch,
                until.millisecondsSinceEpoch,
              )
              .not(),
        ))
        .go();
    await (delete(
      droppedNotifications,
    )..where((row) => row.day.isSmallerThanValue('${dayOf(from)}'))).go();
  }

  static OriginalNotification _originalOf(OriginalNotificationRow row) =>
      OriginalNotification(
        sourceRef: row.id,
        package: row.package,
        key: row.key,
        text: row.original,
        postedAt: DateTime.fromMillisecondsSinceEpoch(
          min(row.postedAt, row.receivedAt),
          isUtc: true,
        ),
        isRecognized: row.parseStatus == ParseStatus.recognized,
        isSummary: row.isSummary,
      );

  static ParseStatus _statusOf(bool isRecognized) =>
      isRecognized ? ParseStatus.recognized : ParseStatus.unrecognized;

  /// The rows of a replica [table], built by [read]. A row that makes it throw
  /// an [Exception], such as the `invalidPayload` of the readers of vektor_core,
  /// comes from a newer server and is left out. Call it once and keep the
  /// stream, not in `build`.
  Stream<List<T>> watchRows<T extends Object>(
    TableInfo<ReplicaTable, ReplicaRow> table,
    T Function(Map<String, Object?> row) read,
  ) => select(table).watch().map((rows) => _readRows(rows, read));

  /// The same once.
  Future<List<T>> readRows<T extends Object>(
    TableInfo<ReplicaTable, ReplicaRow> table,
    T Function(Map<String, Object?> row) read,
  ) async => _readRows(await select(table).get(), read);

  static List<T> _readRows<T extends Object>(
    List<ReplicaRow> rows,
    T Function(Map<String, Object?> row) read,
  ) => [for (final row in rows) ?_tryRead(() => read(_decode(row.json)))];

  /// Deletes everything of the user, also the outbox. The database cannot be
  /// used afterwards. After an error some data is still on the disk, and it can
  /// be called again.
  Future<void> wipe() => _wiping ??= _wipe().onError((error, stack) {
    _wiping = null;
    Error.throwWithStackTrace(error!, stack);
  });

  Future<void> _wipe() async {
    // It is enough that one works, this or the deletion of the file. Both fail
    // here when the other engine has closed the file for its own sign-out.
    var isClean = true;
    try {
      await _empty();
      // Deleted rows are still in the free pages of the file.
      await customStatement('VACUUM');
    } on Object {
      if (_deleteFile == null) rethrow;

      isClean = false;
    }

    await close();

    try {
      await _deleteFile?.call();
    } on Object {
      if (!isClean) rethrow;
    }
  }

  Future<void> _empty() async {
    if (_isEmptied) return;

    // At once: a crash before the file is gone leaves an empty database.
    await transaction(() async {
      // Also the tables of a newer version of the app.
      final tables = await customSelect(
        "SELECT name FROM sqlite_schema WHERE type = 'table' "
        r"AND name NOT LIKE 'sqlite\_%' ESCAPE '\'",
      ).get();

      for (final table in tables) {
        final name = table.read<String>('name').replaceAll('"', '""');
        await customStatement('DELETE FROM "$name"');
      }
    });
    notifyUpdates({for (final table in allTables) TableUpdate.onTable(table)});
    _syncPoint = _start;
    _isEmptied = true;
  }

  void Function(Change) _applyTo(Batch statements) => (change) {
    final Change(:entity, :id, :op, :row) = change;
    // The entity of a newer server. The version of the app that knows it
    // has a higher schema version and loads everything again.
    final table = _replica[entity];
    if (table == null) return;

    switch (op) {
      case ChangeOp.upsert:
        if (row == null) throw ArgumentError.notNull('row');
        statements.insert(
          table,
          RawValuesInsertable<ReplicaRow>({
            'id': Variable(id),
            'json': Variable(jsonEncode(row)),
          }),
          mode: InsertMode.insertOrReplace,
        );
      case ChangeOp.delete:
        statements.deleteWhere(table, (row) => row.id.equals(id));
    }
  };

  /// Every batch has the feed of its `rev`. One without it means that the server
  /// has none now, and the numbers of the last one are old.
  void _saveFeed(Batch statements, Map<String, Object?>? feed) {
    if (feed == null) {
      statements.deleteAll(feedCache);
      return;
    }

    statements.insert(
      feedCache,
      FeedCacheCompanion.insert(id: const Value(1), json: jsonEncode(feed)),
      mode: InsertMode.insertOrReplace,
    );
  }

  Future<_SyncPoint> _readSyncPoint() async {
    final row = await select(syncState).getSingleOrNull();
    if (row == null) return _start;

    final lastSyncAt = row.lastSyncAt;

    return (
      rev: row.rev,
      lastSyncAt: lastSyncAt == null ? null : DateTime.parse(lastSyncAt),
    );
  }

  Future<void> _removeFromOutbox(CommandId id) =>
      (delete(outbox)..where((row) => row.commandId.equals(id.value))).go();
}

Command? _readCommand(String json) =>
    _tryRead(() => CommandCodec.decode(jsonDecode(json)));

DomainError _readFailure(String json) {
  final {'code': code, 'params': params} = _decode(json);
  final known = DomainErrorCode.values.asNameMap()[code];
  if (known == null) throw const FormatException('A code of a newer version');

  return DomainError(known, params! as Map<String, Object?>);
}

Map<String, Object?> _decode(String json) =>
    jsonDecode(json) as Map<String, Object?>;

T? _tryRead<T extends Object>(T Function() read) {
  try {
    return read();
  } on Exception {
    return null;
  }
}
