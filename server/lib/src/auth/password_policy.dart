import 'package:vektor_core/vektor_core.dart';

import '../limits.dart';

abstract final class PasswordPolicy {
  /// A longer password is never hashed.
  static bool isWithinMaxLength(String password) =>
      password.runes.length <= maxPasswordLength;

  /// Throws `weakPassword` with the reason. [temporaryPassword] is the one
  /// being replaced, null if the current password is permanent.
  static void check(
    String password, {
    required String login,
    required String? temporaryPassword,
  }) {
    final reason = switch (password) {
      _ when password.runes.length < minPasswordLength => 'tooShort',
      _ when !isWithinMaxLength(password) => 'tooLong',
      _ when password == login => 'sameAsLogin',
      _ when password == temporaryPassword => 'sameAsTemporary',
      _ => null,
    };

    if (reason != null) {
      throw DomainError(DomainErrorCode.weakPassword, {'reason': reason});
    }
  }
}
