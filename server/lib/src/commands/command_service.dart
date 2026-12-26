import 'package:vektor_core/vektor_core.dart';

import '../auth/auth_context.dart';
import '../store/command_store.dart';
import '../store/scoped_db.dart';
import 'handler_registry.dart';

class CommandService {
  CommandService(this._store, this._clock, RandomSource random)
    : _handlers = HandlerRegistry(_clock, random);

  final CommandStore _store;
  final Clock _clock;
  final HandlerRegistry _handlers;

  /// Applies the command once: a repeated one gets the first answer (D-4). All
  /// in one transaction under the lock of the user (D-5).
  Future<CommandResult> execute(AuthContext ctx, Command command) =>
      _store.transaction(
        ctx.userId,
        (db) async {
          await _checkSession(db, ctx);

          final applied = await findAppliedCommand(db, command.id);
          if (applied != null) return applied;

          final result = await _handlers.of(command).handle(db, command);

          return insertAppliedCommand(
            db,
            command.id,
            ctx.sessionId,
            result,
            at: _clock.now(),
          );
        },
        sessionId: ctx.sessionId,
        ip: ctx.ip,
      );

  /// What [request] would do as a command. Nothing of it stays (D-10).
  Future<ImportPreview> previewImport(AuthContext ctx, ImportRequest request) =>
      _store.trial(
        ctx.userId,
        (db) async {
          await _checkSession(db, ctx);

          return _handlers.previewImport(db, request);
        },
        sessionId: ctx.sessionId,
        ip: ctx.ip,
      );

  /// It may have ended while the request waited for the lock.
  static Future<void> _checkSession(ScopedDb db, AuthContext ctx) async {
    if (!await db.isSessionOpen(ctx.sessionId)) throw const SessionTerminated();
  }
}
