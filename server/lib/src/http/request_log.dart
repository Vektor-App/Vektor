import 'package:shelf/shelf.dart';
import 'package:vektor_core/vektor_core.dart';

import '../log.dart';

/// Logs the method, path, status, duration and user of every request, never
/// the query, headers or body. An error of the handler becomes a 500 here:
/// shelf would print it with its text.
Middleware requestLog(Clock clock, Log log) =>
    (handler) => (request) async {
      final start = clock.now();
      final line = '${request.method} ${request.requestedUri.path}';
      Response response;

      try {
        response = await handler(request);
      } catch (e) {
        log.error(line, e);
        response = Response.internalServerError();
      }

      final ms = clock.now().difference(start).inMilliseconds;
      // No user before sign-in exists.
      log.info('$line ${response.statusCode} ${ms}ms user=-');

      return response;
    };
