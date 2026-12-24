import 'package:vektor_core/vektor_core.dart';

import '../ids.dart';
import '../store/auth_store.dart';

enum AuthEvent {
  userCreated('user_created'),
  loginOk('login_ok'),
  loginFailed('login_failed'),
  loginLocked('login_locked'),
  passwordFailed('password_failed'),
  passwordChanged('password_changed'),
  passwordReset('password_reset'),
  sessionEnded('session_ended');

  const AuthEvent(this.kind);

  final String kind;
}

/// The sign-in log. It has no parameter for a password or a token. `login` is
/// null when no user has it.
class AuthLog {
  AuthLog(this._clock);

  final Clock _clock;

  Future<void> write(
    AuthTx tx,
    AuthEvent event, {
    required String? login,
    UserId? userId,
    SessionId? sessionId,
    EndReason? endReason,
    DeviceId? deviceId,
    String? ip,
  }) => tx.insertEvent(
    at: _clock.now(),
    kind: event.kind,
    login: login,
    userId: userId,
    sessionId: sessionId,
    endReason: endReason,
    deviceId: deviceId,
    ip: ip,
  );
}
