import 'dart:async';

import '../ids.dart';

/// Tells the open requests of this process that a user has new changes.
class RevNotifier {
  final _changes = StreamController<({UserId userId, int rev})>.broadcast();

  Stream<({UserId userId, int rev})> get changes => _changes.stream;

  bool get hasListeners => _changes.hasListener;

  /// Called after the commit, so the listener finds the changes.
  void bump(UserId userId, int rev) {
    if (!_changes.isClosed) _changes.add((userId: userId, rev: rev));
  }

  /// Completes when the user gets a rev above [since], after [timeout], with
  /// [ended] or with [close]. Listens from the moment of the call: read the rev
  /// from the database only after it.
  Future<void> wait(
    UserId userId,
    int since,
    Duration timeout,
    Future<void> ended,
  ) async {
    final done = Completer<void>();

    void finish() {
      if (!done.isCompleted) done.complete();
    }

    final timer = Timer(timeout, finish);
    final subscription = _changes.stream.listen((change) {
      if (change.userId == userId && change.rev > since) finish();
    }, onDone: finish);
    unawaited(ended.then((_) => finish()));

    await done.future;
    timer.cancel();
    await subscription.cancel();
  }

  /// Ends every wait, so a server that stops can answer the open requests.
  Future<void> close() => _changes.close();
}
