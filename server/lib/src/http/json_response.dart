import 'dart:convert';

import 'package:shelf/shelf.dart';
import 'package:vektor_core/vektor_core.dart';

Response jsonResponse(int status, Object? body) =>
    encodedJsonResponse(status, jsonEncode(body));

/// [json] is encoded already, as a text or as its bytes.
Response encodedJsonResponse(int status, Object json) => Response(
  status,
  body: json,
  headers: {'content-type': 'application/json', 'cache-control': 'no-store'},
);

/// Answers a [DomainError] of the handler with `{code, params}`.
Middleware domainErrors() =>
    (handler) => (request) async {
      try {
        return await handler(request);
      } on DomainError catch (e) {
        final status = switch (e.code) {
          DomainErrorCode.wrongCredentials ||
          DomainErrorCode.temporaryPasswordExpired ||
          DomainErrorCode.sessionExpired ||
          DomainErrorCode.sessionTerminated => 401,
          DomainErrorCode.passwordChangeRequired => 403,
          DomainErrorCode.loginLocked || DomainErrorCode.loginBusy => 429,
          _ => 422,
        };

        return jsonResponse(status, {'code': e.code.name, 'params': e.params});
      }
    };
