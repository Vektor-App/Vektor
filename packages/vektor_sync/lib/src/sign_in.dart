import 'package:vektor_core/vektor_core.dart';

class LoginRequest {
  const LoginRequest({
    required this.login,
    required this.password,
    required this.deviceId,
    required this.deviceName,
  });

  final String login;
  final String password;
  final DeviceId deviceId;
  final String deviceName;

  Map<String, Object?> toJson() => {
    'login': login,
    'password': password,
    'deviceId': deviceId.value,
    'deviceName': deviceName,
  };
}

class LoginResult {
  const LoginResult({
    required this.token,
    required this.user,
    required this.mustChangePassword,
  });

  final String token;
  final ({String id, String login}) user;

  /// Until then the session can only change the password or sign out.
  final bool mustChangePassword;
}
