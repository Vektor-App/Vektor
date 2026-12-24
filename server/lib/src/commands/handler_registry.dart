import 'package:vektor_core/vektor_core.dart';

import 'command_handler.dart';
import 'handlers/sessions.dart';
import 'handlers/settings.dart';

class HandlerRegistry {
  HandlerRegistry(Clock clock) : _sessions = SessionsHandler(clock);

  final _settings = const SettingsHandler();
  final SessionsHandler _sessions;

  CommandHandler of(Command command) => switch (command) {
    UpdateSettings() => _settings,
    TerminateSession() => _sessions,
    // Has no handler yet, so it is refused like an unknown type.
    CreateAccount() => throw DomainError.invalidPayload('type'),
  };
}
