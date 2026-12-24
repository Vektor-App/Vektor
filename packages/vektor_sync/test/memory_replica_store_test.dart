import 'package:test/test.dart';
import 'package:vektor_core/vektor_core.dart';
import 'package:vektor_sync/testing.dart';

import 'support/commands.dart';
import 'support/replica_store_contract.dart';

void main() {
  testReplicaStore((clock) async {
    final store = MemoryReplicaStore(clock);

    return (store, (String entity, String id) async => store.row(entity, id));
  });

  test('outbox shows why a command failed', () async {
    final store = MemoryReplicaStore(const SystemClock());
    await store.enqueue(testCommand(0));

    await store.markFailed(
      testCommand(0).id,
      const DomainError(DomainErrorCode.futureDate),
    );

    expect(store.outbox.single.failure!.code, DomainErrorCode.futureDate);
  });
}
