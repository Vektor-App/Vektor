import 'package:shelf/shelf.dart';
import 'package:vektor_core/vektor_core.dart';

import '../ids.dart';
import '../log.dart';

const _userKey = 'vektor.log_user';

class _LogUser {
  UserId? id;
}

/// Names the user of [request] in its log line.
void setLogUser(Request request, UserId id) =>
    (request.context[_userKey] as _LogUser?)?.id = id;

/// Logs the method, path, status, duration and user of every request, never
/// the query, headers or body. An error of the handler becomes a 500 here:
/// shelf would print it with its text.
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
        response = Response.internalServerError();
      }

      final ms = clock.now().difference(start).inMilliseconds;
      log.info(
        '$line ${response.statusCode} ${ms}ms user=${user.id?.value ?? '-'}',
      );

      return response;
    };
