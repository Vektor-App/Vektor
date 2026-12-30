import 'package:shelf/shelf.dart';
import 'package:shelf_router/shelf_router.dart';
import 'package:vektor_core/vektor_core.dart';

import '../auth/auth_context.dart';
import '../auth/auth_service.dart';
import 'client_address.dart';
import 'request_log.dart';

typedef SessionHandler = Future<Response> Function(
  Request request,
  AuthContext auth,
);

const _contextKey = 'vektor.auth';
const _scheme = 'Bearer ';
const _temporarySessionPaths = {'/v1/auth/password', '/v1/auth/logout'};

/// The routes that need a session. A route is given only as a [SessionHandler],
/// and that runs only with the session of the request.
class SessionRouter {
  SessionRouter(this._auth);

  final AuthService _auth;
  final _router = Router();

  late final Handler handler = const Pipeline()
      .addMiddleware(_authentication(_auth))
      .addMiddleware(_tempPasswordGate())
      .addHandler(_router.call);

  void get(String path, SessionHandler run) =>
      _router.get(path, _withSession(run));

  void post(String path, SessionHandler run) =>
      _router.post(path, _withSession(run));

  void delete(String path, SessionHandler run) =>
      _router.delete(path, _withSession(run));

  Handler _withSession(SessionHandler run) =>
      (request) => run(
        request,
        request.context[_contextKey] as AuthContext? ??
            (throw const SessionTerminated()),
      );
}

/// Refuses a wrong token. A request without one goes on to the router, so an
/// unknown path is 404 for anyone.
Middleware _authentication(AuthService auth) =>
    (handler) => (request) async {
      final header = request.headers['authorization'];
      if (header == null) return handler(request);

      if (!header.startsWith(_scheme)) throw const SessionTerminated();
      final context = await auth.authenticate(
        header.substring(_scheme.length),
        ip: clientIp(request),
      );
      setLogUser(request, context.userId);

      return handler(request.change(context: {_contextKey: context}));
    };

/// Lets a session with a temporary password only replace it or sign out.
Middleware _tempPasswordGate() =>
    (handler) => (request) {
      final context = request.context[_contextKey] as AuthContext?;

      if (context != null &&
          context.mustChangePassword &&
          !_temporarySessionPaths.contains(request.requestedUri.path)) {
        throw const DomainError(DomainErrorCode.passwordChangeRequired);
      }

      return handler(request);
    };
