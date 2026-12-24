import '../ids.dart';
import 'db.dart';
import 'scoped_db.dart';

class SyncStore {
  SyncStore(this._db);

  final Db _db;

  /// Everything [run] reads is from one moment. It cannot write, so the sign-in
  /// log needs no address.
  Future<T> snapshot<T>(UserId userId, Future<T> Function(ScopedDb db) run) =>
      _db.snapshot((tx) => run(ScopedDb(tx, userId, ip: null)));
}
