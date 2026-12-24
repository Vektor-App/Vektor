import 'package:vektor_core/vektor_core.dart';

import '../../auth/auth_log.dart';
import '../../ids.dart';
import '../../store/auth_store.dart';
import '../../store/scoped_db.dart';
import '../command_handler.dart';

class SessionsHandler implements CommandHandler<TerminateSession> {
  SessionsHandler(this._clock) : _log = AuthLog(_clock);

  final Clock _clock;
  final AuthLog _log;

  @override
  Future<Object?> handle(ScopedDb db, TerminateSession command) async {
    final hasEnded = await db.endSession(
      SessionId(command.sessionId),
      EndReason.terminated,
      _log,
      at: _clock.now(),
    );
    if (!hasEnded) throw const DomainError(DomainErrorCode.notFound);

    return null;
  }
}
