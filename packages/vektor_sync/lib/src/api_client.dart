import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:vektor_core/vektor_core.dart';

import 'api_errors.dart';
import 'limits.dart';
import 'sign_in.dart';

/// The HTTP interface of the server. One client belongs to one session: after
/// [login] a new one is made with the token. The address is an origin, such as
/// `https://vektor.example`, without a path.
///
/// Every method throws [ServerUnavailable], [SessionExpired],
/// [SessionTerminated] or another [DomainError] of the server.
class ApiClient {
  ApiClient(this._serverUrl, this._http, {this._token})
    : assert(_serverUrl.path.isEmpty || _serverUrl.path == '/');

  final Uri _serverUrl;
  final http.Client _http;
  final String? _token;

  Future<LoginResult> login(LoginRequest request) async {
    final json = await _json('POST', '/v1/auth/login', body: request.toJson());

    return switch (json) {
      {
        'token': final String token,
        'user': {'id': final String id, 'login': final String login},
        'mustChangePassword': final bool mustChangePassword,
      } =>
        LoginResult(
          token: token,
          user: (id: id, login: login),
          mustChangePassword: mustChangePassword,
        ),
      _ => throw const ServerUnavailable(),
    };
  }

  Future<void> changePassword(String current, String next) => _send(
    'POST',
    '/v1/auth/password',
    body: {'current': current, 'next': next},
    success: 204,
  );

  Future<void> logout() => _send('POST', '/v1/auth/logout', success: 204);

  Future<CommandResult> command(Command command) async {
    final json = await _json(
      'POST',
      '/v1/commands',
      body: CommandCodec.encode(command),
    );

    return switch (json) {
      {'rev': final int rev} => CommandResult(rev, json['result']),
      _ => throw const ServerUnavailable(),
    };
  }

  /// What an import of the statement would do. Nothing is recorded.
  Future<ImportPreview> previewImport(ImportRequest request) async {
    final json = await _json(
      'POST',
      '/v1/import/preview',
      body: request.toJson(),
    );

    try {
      return ImportPreview.fromJson(json);
    } on DomainError {
      // Not a refusal of the server: its answer cannot be read.
      throw const ServerUnavailable();
    }
  }

  /// All data of the user as the content of one JSON file. [abort] ends the
  /// request at once, with [ServerUnavailable]. Throws [ServerTooOld].
  Stream<List<int>> export({Future<void>? abort}) async* {
    final file = await _send(
      'GET',
      '/v1/export',
      timeout: exportTimeout,
      abort: abort,
      isNew: true,
    );

    // The page of a proxy would be taken for a copy of the data.
    yield _object(file)?['formatVersion'] is int
        ? file
        : throw const ServerUnavailable();
  }

  /// Deletes the user with all data and ends every session. Throws
  /// [ServerTooOld].
  Future<void> deleteMe(String password) => _send(
    'DELETE',
    '/v1/me',
    body: {'password': password},
    success: 204,
    isNew: true,
  );

  /// Without changes the server answers after [wait]. [abort] ends the request
  /// at once, with [ServerUnavailable].
  Future<SyncBatch> sync(
    int since,
    LocalDate feedFor,
    Duration wait, {
    Future<void>? abort,
  }) async {
    final json = await _json(
      'GET',
      '/v1/sync',
      query: {
        'since': '$since',
        'feedFor': '$feedFor',
        'wait': '${wait.inSeconds}',
      },
      timeout: requestTimeout + wait,
      abort: abort,
    );

    try {
      final batch = SyncBatch.fromJson(json);
      final isWhole = batch.changes.every(
        (change) => change.op == ChangeOp.delete || change.row != null,
      );
      // Else the client would ask for the same page for ever.
      final movesOn = !batch.hasMore || batch.rev > since;

      return isWhole && movesOn ? batch : throw const ServerUnavailable();
    } on DomainError {
      // Not a refusal of the server: its answer cannot be read.
      throw const ServerUnavailable();
    }
  }

  Future<Map<String, Object?>> _json(
    String method,
    String path, {
    Map<String, String>? query,
    Object? body,
    Duration timeout = requestTimeout,
    Future<void>? abort,
  }) async {
    final answer = await _send(
      method,
      path,
      query: query,
      body: body,
      timeout: timeout,
      abort: abort,
    );

    return _object(answer) ?? (throw const ServerUnavailable());
  }

  /// Returns the body of an answer with the status [success]. A server that is
  /// older than this app can lack a route that [isNew].
  Future<List<int>> _send(
    String method,
    String path, {
    Map<String, String>? query,
    Object? body,
    int success = 200,
    bool isNew = false,
    Duration timeout = requestTimeout,
    Future<void>? abort,
  }) async {
    final ended = Completer<void>();

    void end() {
      if (!ended.isCompleted) ended.complete();
    }

    final timer = Timer(timeout, end);
    unawaited(abort?.then((_) => end()));

    // The API has no redirects, and the token must not follow one.
    final request =
        http.AbortableRequest(
            method,
            _serverUrl.resolve(path).replace(queryParameters: query),
            abortTrigger: ended.future,
          )
          ..followRedirects = false
          ..headers.addAll({
            if (_token != null) 'authorization': 'Bearer $_token',
            if (body != null) 'content-type': 'application/json',
          });
    if (body != null) request.bodyBytes = utf8.encode(jsonEncode(body));

    try {
      // The trigger alone does not end a request that is still connecting.
      final response = await Future.any([
        _http.send(request).then(http.Response.fromStream),
        ended.future.then((_) => throw const ServerUnavailable()),
      ]);

      if (isNew && response.statusCode == 404) throw const ServerTooOld();

      return response.statusCode == success
          ? response.bodyBytes
          : throw _error(response.statusCode, _object(response.bodyBytes));
    } on DomainError {
      rethrow;
    } on Exception {
      // Its text can hold the request, so it goes no further.
      throw const ServerUnavailable();
    } finally {
      timer.cancel();
    }
  }
}

/// Null for anything but a JSON object.
Map<String, Object?>? _object(List<int> body) {
  try {
    return switch (jsonDecode(utf8.decode(body))) {
      final Map<String, Object?> json => json,
      _ => null,
    };
  } on FormatException {
    return null;
  }
}

/// Only an answer that is surely from the server counts as a refusal. A proxy
/// can answer with any status too.
DomainError _error(int status, Map<String, Object?>? json) {
  final name = json?['code'];
  final code = DomainErrorCode.values
      .where((code) => code.name == name)
      .firstOrNull;
  final params = switch (json?['params']) {
    final Map<String, Object?> params => params,
    _ => const <String, Object?>{},
  };

  return switch ((status, code)) {
    (401, DomainErrorCode.sessionExpired) => const SessionExpired(),
    (401, DomainErrorCode.sessionTerminated) => const SessionTerminated(),
    (
      401,
      final DomainErrorCode code &&
          (DomainErrorCode.wrongCredentials ||
              DomainErrorCode.temporaryPasswordExpired),
    ) ||
    (
      403,
      final DomainErrorCode code && DomainErrorCode.passwordChangeRequired,
    ) ||
    (429, final DomainErrorCode code && DomainErrorCode.loginLocked) ||
    (422, final DomainErrorCode code) => DomainError(code, params),
    // The limit of the reverse proxy has no JSON.
    (429, _) => const DomainError(DomainErrorCode.loginBusy),
    // A command that is too large will never be accepted.
    (413, _) => DomainError.invalidPayload(''),
    // A code of a newer server.
    (422, null) when name is String => DomainError.invalidPayload(''),
    _ => const ServerUnavailable(),
  };
}
