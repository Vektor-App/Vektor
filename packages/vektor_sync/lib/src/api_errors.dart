import 'package:vektor_core/vektor_core.dart';

/// No answer, or one that is not from the server. A command may still have been
/// applied: it is safe only to send the same one again.
class ServerUnavailable extends DomainError {
  const ServerUnavailable() : super(DomainErrorCode.serverUnavailable);
}

/// The server has no such route, so nothing has happened.
class ServerTooOld extends DomainError {
  const ServerTooOld() : super(DomainErrorCode.serverTooOld);
}

/// The device is offline and the command was not sent.
class ConnectionNeeded extends DomainError {
  const ConnectionNeeded() : super(DomainErrorCode.connectionNeeded);
}

/// The session was idle for too long: the client keeps its data.
class SessionExpired extends DomainError {
  const SessionExpired() : super(DomainErrorCode.sessionExpired);
}

/// The session ended for any other reason: the client wipes its data.
class SessionTerminated extends DomainError {
  const SessionTerminated() : super(DomainErrorCode.sessionTerminated);
}
