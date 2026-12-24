import 'package:vektor_sync/testing.dart';

import 'support/replica_store_contract.dart';

void main() {
  testReplicaStore((clock) async {
    final store = MemoryReplicaStore(clock);

    return (
      store,
      (String entity, String id) async => store.row(entity, id),
      () async => store.outbox,
    );
  });
}
