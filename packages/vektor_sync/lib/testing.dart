import 'package:vektor_core/vektor_core.dart';

import 'src/replica_store.dart';

/// Keeps everything in memory.
class MemoryReplicaStore implements ReplicaStore {
  MemoryReplicaStore(this._clock);

  final Clock _clock;
  var _rows = <(String entity, String id), Map<String, Object?>>{};
  final _outbox = <CommandId, OutboxEntry>{};

  @override
  int rev = 0;

  @override
  DateTime? lastSyncAt;

  /// Every entry, with the failed ones.
  List<OutboxEntry> get outbox => [..._outbox.values];

  Map<String, Object?>? row(String entity, String id) => _rows[(entity, id)];

  List<Map<String, Object?>> rowsOf(String entity) => [
    for (final MapEntry(:key, :value) in _rows.entries)
      if (key.$1 == entity) value,
  ];

  @override
  Future<void> applyBatch(SyncBatch batch) async {
    final rows = {..._rows};

    for (final Change(:entity, :id, :op, :row) in batch.changes) {
      switch (op) {
        case ChangeOp.upsert:
          rows[(entity, id)] = row ?? (throw ArgumentError.notNull('row'));
        case ChangeOp.delete:
          rows.remove((entity, id));
      }
    }

    _rows = rows;
    rev = batch.rev;
    lastSyncAt = _clock.now();
  }

  @override
  Future<void> enqueue(Command command) async =>
      _outbox.putIfAbsent(command.id, () => OutboxEntry(command));

  @override
  Future<List<OutboxEntry>> pending() async => [
    for (final entry in _outbox.values)
      if (entry.failure == null) entry,
  ];

  @override
  Future<void> markSent(CommandId id, int rev) async => _outbox.remove(id);

  @override
  Future<void> markFailed(CommandId id, DomainError error) async {
    if (_outbox[id] case final entry?) {
      _outbox[id] = OutboxEntry(entry.command, failure: error);
    }
  }

  @override
  Future<void> discard(CommandId id) async => _outbox.remove(id);
}
