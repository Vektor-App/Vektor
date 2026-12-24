import 'dart:async';
import 'dart:io';

import 'package:shelf/shelf.dart';
import 'package:vektor_core/vektor_core.dart';

import '../ids.dart';
import '../log.dart';
import '../store/db_exception.dart';

const _userKey = 'vektor.log_user';

class _LogUser {
  UserId? id;
}

/// Names the user of [request] in its log line.
void setLogUser(Request request, UserId id) =>
    (request.context[_userKey] as _LogUser?)?.id = id;

/// Logs the method, path, status, duration and user of every request, never
/// the query, headers or body. An error of the handler becomes an answer here:
/// shelf would print it with its text. An error of the database is a 503, so the
/// client sends the same command again.
Middleware requestLog(Clock clock, Log log) =>
    (handler) => (request) async {
      final start = clock.now();
      final user = _LogUser();
      final line = '${request.method} ${request.requestedUri.path}';
      Response response;

      try {
        response = await handler(request.change(context: {_userKey: user}));
      } catch (e) {
        log.error(line, e);
        response = Response(_isDatabaseError(e) ? 503 : 500);
      }

      final ms = clock.now().difference(start).inMilliseconds;
      log.info(
        '$line ${response.statusCode} ${ms}ms user=${user.id?.value ?? '-'}',
      );

      return response;
    };

/// The database is the only thing the server connects to. It gives a
/// [SocketException] when it is down and a [TimeoutException] when no connection
/// gets free.
bool _isDatabaseError(Object error) =>
    error is DbException ||
    error is SocketException ||
    error is TimeoutException;
