import 'package:vektor_core/vektor_core.dart';

import '../ids.dart';

/// Who makes a request.
class AuthContext {
  const AuthContext({
    required this.userId,
    required this.sessionId,
    required this.mustChangePassword,
    this.ip,
  });

  final UserId userId;
  final SessionId sessionId;

  /// The address of the client, for the sign-in log.
  final String? ip;

  /// The session was started with a temporary password.
  final bool mustChangePassword;
}

/// A session that has just started.
class Session {
  const Session({
    required this.id,
    required this.userId,
    required this.login,
    required this.mustChangePassword,
  });

  final SessionId id;
  final UserId userId;
  final String login;
  final bool mustChangePassword;
}

/// The session was idle for too long: the client keeps its data.
class SessionExpired extends DomainError {
  const SessionExpired() : super(DomainErrorCode.sessionExpired);
}

/// The session ended for any other reason or never existed: the client wipes
/// its data.
class SessionTerminated extends DomainError {
  const SessionTerminated() : super(DomainErrorCode.sessionTerminated);
}

class LoginAlreadyExists implements Exception {
  const LoginAlreadyExists();
}
