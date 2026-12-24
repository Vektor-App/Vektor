import 'package:vektor_core/vektor_core.dart';

import '../auth/auth_context.dart';
import '../auth/auth_service.dart';
import '../limits.dart';

const _usage = '''
Usage:
  vektor-admin create-user <login>
  vektor-admin reset-password <login>
  vektor-admin list-users''';

/// The console commands of the administrator (UC-27).
class AdminCli {
  AdminCli(this._auth, this._out, this._err);

  final AuthService _auth;
  final StringSink _out;
  final StringSink _err;

  /// Returns the exit code.
  Future<int> run(List<String> args) async {
    try {
      switch (args) {
        case ['create-user', final login]:
          _printPassword(login, await _auth.createUser(login));
        case ['reset-password', final login]:
          _printPassword(login, await _auth.resetPassword(login));
        case ['list-users']:
          await _listUsers();
        default:
          // Without the arguments: one of them may be a password.
          return _fail(_usage);
      }
    } on LoginAlreadyExists {
      return _fail('login already exists');
    } on DomainError catch (e) {
      return _fail(switch (e.code) {
        DomainErrorCode.userNotFound => 'user not found',
        DomainErrorCode.invalidPayload =>
          'a login has 1 to $maxNameLength characters and no spaces',
        _ => '$e',
      });
    }

    return 0;
  }

  void _printPassword(String login, String password) => _out.writeln(
    'Temporary password for $login, valid for '
    '${temporaryPasswordTtl.inHours} hours: $password',
  );

  Future<void> _listUsers() async {
    for (final (:login, :lastSignInAt) in await _auth.listUsers()) {
      final date = lastSignInAt?.toUtc().toIso8601String().substring(0, 10);
      _out.writeln('$login\t${date ?? 'never'}');
    }
  }

  int _fail(String message) {
    _err.writeln(message);

    return 1;
  }
}
