import 'package:vektor_core/vektor_core.dart';

/// A record that waits for the server.
class OutboxEntry {
  const OutboxEntry(this.command, {this.failure});

  final Command command;

  /// Why the server refused it. Such an entry is not sent again.
  final DomainError? failure;
}

/// The data of one user on this device: the replica and the outbox.
///
/// A store on a disk keeps [rev] and [lastSyncAt] in memory, because they are
/// read at once, and resets them when it is wiped. Two browser tabs can have the
/// same data open: a change made by one must reach the values of the other, or
/// it would ask for changes from a rev that its data does not have.
abstract interface class ReplicaStore {
  /// Where the replica ends. 0 before the first sync.
  int get rev;

  /// The moment of the last [applyBatch].
  DateTime? get lastSyncAt;

  /// Applies the changes in their order together with [rev] and [lastSyncAt],
  /// all or nothing. A batch without changes only moves [lastSyncAt].
  Future<void> applyBatch(SyncBatch batch);

  /// A command that is already there is not added again and, if it has failed,
  /// stays failed.
  Future<void> enqueue(Command command);

  /// The entries to send, in the order of creation, without the failed ones.
  Future<List<OutboxEntry>> pending();

  /// The server has applied the command at [rev]: it is not sent again. A store
  /// that shows unsent entries keeps it until the replica has this rev, so the
  /// numbers never miss it nor have it twice.
  Future<void> markSent(CommandId id, int rev);

  /// Keeps the entry with the reason, until the user discards it.
  Future<void> markFailed(CommandId id, DomainError error);

  Future<void> discard(CommandId id);
}
