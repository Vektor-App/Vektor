import 'dart:convert';

import 'package:shelf/shelf.dart';
import 'package:vektor_core/vektor_core.dart';

import '../auth/auth_context.dart';
import '../auth/auth_service.dart';
import 'json_response.dart';

class AuthRoutes {
  AuthRoutes(this._auth);

  final AuthService _auth;

  Future<Response> login(Request request) async {
    final body = await _readBody(request);
    final deviceName = _string(body, 'deviceName');

    if (deviceName.trim().isEmpty || deviceName.length > maxNameLength) {
      throw DomainError.invalidPayload('deviceName');
    }

    final (session, token) = await _auth.login(
      _login(body),
      _string(body, 'password'),
      _deviceId(body),
      deviceName,
    );

    return jsonResponse(200, {
      'token': token,
      'user': {'id': session.userId.value, 'login': session.login},
      'mustChangePassword': session.mustChangePassword,
    });
  }

  Future<Response> changePassword(Request request, AuthContext auth) async {
    final body = await _readBody(request);
    await _auth.changePassword(
      auth,
      _string(body, 'current'),
      _string(body, 'next'),
    );

    return Response(204);
  }

  Future<Response> logout(Request request, AuthContext auth) async {
    await _auth.logout(auth);

    return Response(204);
  }
}

Future<Map<String, Object?>> _readBody(Request request) async {
  try {
    if (jsonDecode(await request.readAsString())
        case final Map<String, Object?> body) {
      return body;
    }
  } on FormatException {
    // The text of the exception repeats the body.
  }

  throw DomainError.invalidPayload('');
}

// PostgreSQL does not store the character 0 in a text.
String _string(Map<String, Object?> body, String field) =>
    switch (body[field]) {
      final String text when !text.contains('\u0000') => text,
      _ => throw DomainError.invalidPayload(field),
    };

// A longer login belongs to no user, but would be written to the sign-in log.
String _login(Map<String, Object?> body) {
  final login = _string(body, 'login');

  return login.length <= maxNameLength
      ? login
      : throw DomainError.invalidPayload('login');
}

DeviceId _deviceId(Map<String, Object?> body) {
  try {
    return DeviceId.parse(_string(body, 'deviceId'));
  } on FormatException {
    throw DomainError.invalidPayload('deviceId');
  }
}
