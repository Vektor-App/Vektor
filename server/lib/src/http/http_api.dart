import 'dart:convert';
import 'dart:io';

import 'package:shelf/shelf.dart';
import 'package:shelf_router/shelf_router.dart';
import 'package:vektor_core/vektor_core.dart';

import '../auth/auth_service.dart';
import '../commands/command_service.dart';
import '../limits.dart';
import '../log.dart';
import '../store/rev_notifier.dart';
import '../store/sync_store.dart';
import 'auth_routes.dart';
import 'body_limit.dart';
import 'client_address.dart';
import 'command_routes.dart';
import 'export_routes.dart';
import 'json_response.dart';
import 'request_log.dart';
import 'security_headers.dart';
import 'session_router.dart';
import 'sync_routes.dart';
import 'web_files.dart';

class HttpApi {
  HttpApi({
    required this._checkDatabase,
    required this._auth,
    required this._commands,
    required this._sync,
    required this._revs,
    required this._clock,
    required this._log,
    this._web,
    this._trustedProxy,
  });

  final Future<void> Function() _checkDatabase;
  final AuthService _auth;
  final CommandService _commands;
  final SyncStore _sync;
  final RevNotifier _revs;
  final Clock _clock;
  final Log _log;

  /// The web build. Without it a path outside `/v1/` is 404.
  final Directory? _web;

  /// The only peer whose `X-Forwarded-For` is used.
  final InternetAddress? _trustedProxy;
  ({DateTime at, Future<bool> isUp})? _lastCheck;

  late final Handler handler = const Pipeline()
      .addMiddleware(addSecurityHeaders)
      .addMiddleware(requestLog(_clock, _log))
      .addMiddleware(clientAddress(_trustedProxy))
      .addMiddleware(
        bodyLimit(
          byPath: const {
            // Only for `importStatement`, see CommandRoutes.
            '/v1/commands': maxImportBodyBytes,
            '/v1/import/preview': maxImportBodyBytes,
          },
        ),
      )
      .addMiddleware(domainErrors())
      .addHandler(_router().call);

  late final _authRoutes = AuthRoutes(_auth);
  late final _commandRoutes = CommandRoutes(_commands);

  Router _router() {
    final router = Router()
      ..get('/health', _health)
      ..post('/v1/auth/login', _authRoutes.login)
      ..mount('/v1', _sessionRouter.handler)
      ..all('/v1/<path|.*>', (Request _) => Response.notFound(null));

    if (_web case final web?) router.get('/<path|.*>', webFiles(web));

    return router;
  }

  late final _sessionRouter = SessionRouter(_auth)
    ..post('/auth/password', _authRoutes.changePassword)
    ..post('/auth/logout', _authRoutes.logout)
    ..post('/commands', _commandRoutes.execute)
    ..post('/import/preview', _commandRoutes.previewImport)
    ..get(
      '/sync',
      SyncRoutes(_sync, _commands.settleShared, _revs, _clock, _log).sync,
    )
    ..get('/export', ExportRoutes(_sync, _clock).export)
    ..delete('/me', _authRoutes.deleteMe);

  Future<Response> _health(Request request) async {
    final isUp = await _isDatabaseUp();

    return Response(
      isUp ? 200 : 503,
      body: jsonEncode({'status': isUp ? 'up' : 'down'}),
      headers: {
        'content-type': 'application/json',
        'cache-control': 'no-store',
      },
    );
  }

  /// Keeps the future, so requests during a check share it.
  Future<bool> _isDatabaseUp() {
    final now = _clock.now();
    final last = _lastCheck;
    if (last != null && now.difference(last.at).abs() < healthCacheTtl) {
      return last.isUp;
    }

    final isUp = _runCheck();
    _lastCheck = (at: now, isUp: isUp);

    return isUp;
  }

  Future<bool> _runCheck() async {
    try {
      await _checkDatabase();

      return true;
    } catch (e) {
      _log.error('health check', e);

      return false;
    }
  }
}
