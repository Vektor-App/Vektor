import 'package:postgres/postgres.dart';

import '../ids.dart';
import '../limits.dart';
import '../slots.dart';
import 'db_exception.dart';
import 'user_lock.dart';

export 'db_exception.dart';

typedef Tx = TxSession;

/// The connection pool of the server.
class Db {
  Db(String url)
    : _pool = Pool.withUrl(_withLimits(url)),
      redactedUrl = _redact(url);

  final Pool<void> _pool;
  final Map<UserId, Slots> _turns = {};

  /// The database URL without the password and the parameters.
  final String redactedUrl;

  /// Completes if PostgreSQL answers within [databasePingTimeout].
  Future<void> ping() => _translate(
    () => _pool
        .execute('SELECT 1', timeout: databasePingTimeout)
        .timeout(databasePingTimeout),
  );

  Future<T> transaction<T>(Future<T> Function(Tx tx) run) =>
      _translate(() => _pool.runTx(run));

  /// The same under the lock of the user (D-5). One at a time, without a
  /// connection for the ones that wait: the lock would keep one for each. Only
  /// so many commands wait. A sign-in, a change of the password and the end of a
  /// session always do, so nobody with a token can keep the user out.
  ///
  /// With [others], whose data changes too, under their locks as well. Always in
  /// the order of the ids: two of them cannot wait for each other. When there are
  /// more of them after the wait for the locks, it starts anew with all.
  Future<T> transactionOf<T>(
    UserId user,
    Future<T> Function(Tx tx) run, {
    required bool isCommand,
    Future<List<UserId>> Function(Tx tx)? others,
  }) async {
    final turns = _turns[user] ??= Slots(1, maxWaiting: maxWaitingCommands);
    Future<Set<String>> all(Tx tx) async => {
      user.value,
      for (final id in await others?.call(tx) ?? const <UserId>[]) id.value,
    };
    Future<T> act(Tx tx) async {
      final ids = await all(tx);

      for (final id in ids.toList()..sort()) {
        await lockUser(tx, UserId(id));
      }

      if (others != null && !ids.containsAll(await all(tx))) {
        throw const _MoreOthers();
      }

      return run(tx);
    }

    try {
      return await turns.run(() async {
        while (true) {
          try {
            return await transaction(act);
          } on _MoreOthers {
            continue;
          }
        }
      }, isLimited: isCommand);
    } finally {
      if (turns.isIdle) _turns.remove(user);
    }
  }

  /// Reads the database as it is at the first query of [run].
  Future<T> snapshot<T>(Future<T> Function(Tx tx) run) => _translate(
    () => _pool.runTx(
      run,
      settings: TransactionSettings(
        isolationLevel: IsolationLevel.repeatableRead,
        accessMode: AccessMode.readOnly,
      ),
    ),
  );

  Future<void> close() => _pool.close();

  static Future<T> _translate<T>(Future<T> Function() run) async {
    try {
      return await run();
    } on ServerException catch (e) {
      throw DbException(e.code);
    } on PgException {
      // For example, a connection that was lost.
      throw DbException(null);
    }
  }

  // Pool.withUrl takes its settings only from the URL. An attempt to connect
  // holds up the next ones, so it may not outlive a ping.
  static String _withLimits(String url) {
    final uri = Uri.parse(url);

    return uri
        .replace(
          queryParameters: {
            ...uri.queryParameters,
            'connect_timeout': '${databasePingTimeout.inSeconds}',
            'max_connection_count': '$databaseConnections',
          },
        )
        .toString();
  }

  // Up to the last @, because a password can contain any character.
  static String _redact(String url) => url
      .replaceFirstMapped(
        RegExp('//([^:/@]*).*@'),
        (match) => '//${match[1]}:***@',
      )
      .split('?')
      .first;
}

/// Somebody has come whose lock is not taken: it cannot be taken out of order.
class _MoreOthers implements Exception {
  const _MoreOthers();
}
