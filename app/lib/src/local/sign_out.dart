import 'package:vektor_core/vektor_core.dart';
import 'package:vektor_sync/vektor_sync.dart';

import 'session_prefs.dart';

/// A sign-out would lose records that the server has not got.
class UnsentRecords implements Exception {
  const UnsentRecords(this.count);

  /// Null when the data cannot be opened.
  final int? count;
}

/// Ends one session on this device and deletes its data.
class SignOut {
  SignOut({
    required this._prefs,
    required this._api,
    required this._countUnsent,
    required this._wipe,
    this._engine,
  });

  final SessionPrefs _prefs;
  final ApiClient _api;

  /// Null when the data cannot be opened: then nothing is synced.
  final SyncEngine? _engine;
  final Future<int?> Function() _countUnsent;
  final Future<void> Function() _wipe;

  Future<void>? _wiping;

  /// Throws [UnsentRecords] when there are any and their loss is not
  /// [confirmedUnsent]; the user is still signed in then. [start] is called when
  /// the sign-out begins: from then on the caller starts nothing with the engine
  /// before this future completes. If it returns false, nothing is done.
  ///
  /// Without a connection the server keeps the session, but nobody has its token
  /// any more. After another error some data is still on the device, and the
  /// token too, so the next start of the app does not hide it.
  Future<void> run({
    required bool confirmedUnsent,
    bool Function()? start,
  }) async {
    if (!confirmedUnsent) await _checkUnsent();
    if (start != null && !start()) return;

    await _engine?.stop();
    // One can have been on its way to the outbox.
    if (!confirmedUnsent) await _checkUnsent();

    try {
      await _api.logout();
    } on DomainError {
      // No connection, or the session has already ended.
    }

    await _delete();
  }

  /// The session has ended on the server. Can be repeated after an error.
  Future<void> wipeAfterTermination() async {
    await _engine?.stop();
    await _delete();
  }

  Future<void> _checkUnsent() async {
    int? count;
    try {
      count = await _countUnsent();
    } on Object {
      // Not known, as if the data could not be opened.
    }

    if (count != 0) throw UnsentRecords(count);
  }

  /// Once, also when the user signs out while the end of the session is found
  /// out: a second one would delete the token of the next user.
  Future<void> _delete() => _wiping ??= _deleteAll().onError((error, stack) {
    _wiping = null;
    Error.throwWithStackTrace(error!, stack);
  });

  // The token is the last: it leads back here if the app is closed meanwhile.
  Future<void> _deleteAll() async {
    await _wipe();
    await _prefs.clearToken();
  }
}
