import 'dart:async';

import '../ids.dart';

/// Tells the open requests of this process that a user has new changes.
class RevNotifier {
  final _changes = StreamController<({UserId userId, int rev})>.broadcast();

  Stream<({UserId userId, int rev})> get changes => _changes.stream;

  /// Called after the commit, so the listener finds the changes.
  void bump(UserId userId, int rev) => _changes.add((userId: userId, rev: rev));
}
