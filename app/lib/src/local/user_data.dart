import 'dart:async';

import 'package:drift/drift.dart' show ComparableExpr;
import 'package:vektor_core/vektor_core.dart';
import 'package:vektor_sync/vektor_sync.dart';

import 'account.dart';
import 'local_db.dart';
import 'settings.dart';

/// The feed on this device. Without a [view] the server could not compute it, or
/// it [isUnreadable]: it is of a newer version than the app.
typedef SavedFeed = ({FeedView? view, bool isUnreadable});

/// What the screens read of the data of a user, and how they change it.
class UserData {
  UserData(
    this._db,
    this.engine,
    this._clock,
    this._random, {
    this._syncTimeout = const Duration(seconds: 10),
  });

  final LocalDb _db;
  final SyncEngine engine;
  final Clock _clock;
  final RandomSource _random;

  /// How long a saved change may take to come back.
  final Duration _syncTimeout;

  /// Null until the first sync.
  late final Stream<Settings?> settings = _db
      .watchRows(_db.users, Settings.fromJson)
      .map((rows) => rows.firstOrNull);

  /// Without the archived ones, by name.
  late final Stream<List<Account>> accounts = _db
      .watchRows(_db.accounts, Account.fromJson)
      .map(
        (rows) => [
          for (final account in rows)
            if (!account.isArchived) account,
        ]..sort(_byName),
      );

  /// The archived ones count too: from the first one on the server keeps the
  /// main currency.
  late final Stream<bool> hasAccounts = _db
      .watchRows(_db.accounts, Account.fromJson)
      .map((rows) => rows.isNotEmpty);

  /// As the server has computed it last.
  late final Stream<SavedFeed> feed = _db.watchFeed().map(_readFeed);

  /// Of the [feed], by the id of the account.
  late final Stream<Map<String, BalanceView>> balances = feed.map(
    (feed) => {
      for (final balance
          in feed.view?.current.balances ?? const <BalanceView>[])
        balance.accountId: balance,
    },
  );

  DateTime now() => _clock.now();

  CommandId newCommandId() => CommandId.random(_random);

  /// Needs a connection. Completes when the change is in the replica too, so the
  /// screens show it. Throws [ServerUnavailable] also when it was saved but does
  /// not come back: the same command can be sent again.
  Future<void> submit(Command command) async {
    final CommandResult result;

    try {
      result = await engine.submit(command);
    } on DomainError catch (error) {
      // Another device was faster.
      if (command is DeleteAccount && error.code == DomainErrorCode.notFound) {
        return;
      }

      rethrow;
    }

    await _reached(result.rev);
    // The screens read the replica again a moment after it has changed.
    await settings.take(1).drain<void>();
  }

  Future<void> _reached(int rev) async {
    if (_db.rev >= rev) return;

    final reached = Completer<void>();
    void fail() {
      if (!reached.isCompleted) {
        reached.completeError(const ServerUnavailable());
      }
    }

    final saved = _db.select(_db.syncState)
      ..where((row) => row.rev.isBiggerOrEqualValue(rev));
    final timer = Timer(_syncTimeout, fail);
    final replica = saved.watch().listen((rows) {
      if (rows.isNotEmpty && !reached.isCompleted) reached.complete();
    }, onDone: fail);
    final connection = engine.status.listen((status) {
      if (!status.online) fail();
    });

    try {
      await reached.future;
    } finally {
      timer.cancel();
      await replica.cancel();
      await connection.cancel();
    }
  }
}

int _byName(Account a, Account b) {
  final byName = a.name.toLowerCase().compareTo(b.name.toLowerCase());

  return byName == 0 ? a.id.compareTo(b.id) : byName;
}

SavedFeed _readFeed(Map<String, Object?>? json) {
  try {
    return (
      view: json == null ? null : FeedView.fromJson(json),
      isUnreadable: false,
    );
  } on DomainError {
    return (view: null, isUnreadable: true);
  }
}
