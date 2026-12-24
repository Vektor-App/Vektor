import 'package:vektor_core/vektor_core.dart';

import 'command_handler.dart';
import 'handlers/accounts.dart';
import 'handlers/sessions.dart';
import 'handlers/settings.dart';

class HandlerRegistry {
  HandlerRegistry(Clock clock, RandomSource random)
    : _accounts = AccountsHandler(clock, random),
      _sessions = SessionsHandler(clock),
      _settings = SettingsHandler(clock, random);

  final AccountsHandler _accounts;
  final SessionsHandler _sessions;
  final SettingsHandler _settings;

  CommandHandler of(Command command) => switch (command) {
    UpdateSettings() => _settings,
    TerminateSession() => _sessions,
    CreateAccount() || DeleteAccount() => _accounts,
  };
}
