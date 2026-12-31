import 'package:vektor_core/vektor_core.dart';

import '../auth/auth_context.dart';
import '../ids.dart';
import '../ledger/shared_ledger.dart';
import '../limits.dart';
import '../slots.dart';
import '../store/command_store.dart';
import '../store/pair_store.dart';
import '../store/scoped_db.dart';
import '../store/shared_store.dart';
import 'handler_registry.dart';

class CommandService {
  CommandService(this._store, this._clock, RandomSource random)
    : _handlers = HandlerRegistry(_clock, random),
      _ledger = SharedLedger(_clock, random);

  final CommandStore _store;
  final Clock _clock;
  final HandlerRegistry _handlers;
  final SharedLedger _ledger;

  final _imports = Slots(maxConcurrentImports, wait: importSlotWait);

  /// Who previews or imports a statement now, or waits for it.
  final Set<UserId> _importing = {};

  /// Applies the command once: a repeated one gets the first answer (D-4). All
  /// in one transaction under the lock of the user (D-5).
  Future<CommandResult> execute(AuthContext ctx, Command command) =>
      command is ImportStatement
      ? _import(ctx, () => _execute(ctx, command))
      : _execute(ctx, command);

  Future<CommandResult> _execute(AuthContext ctx, Command command) =>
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
        partners: switch (command) {
          InvitePartner(:final login) => (db) async => [
            ?(await findUserByLogin(db, login))?.id,
          ],
          AnswerInvitation(:final pairId) ||
          BreakPair(:final pairId) ||
          SetDefaultShares(
            :final pairId,
          ) => (db) async => [?(await findPartner(db, pairId))?.id],
          RecordSharedExpense(:final pairId) ||
          RecordSettlement(:final pairId) => (db) => _sharing(db, pairId),
          EditSharedExpense(expenseId: final id) ||
          DeleteSharedExpense(expenseId: final id) ||
          EditSettlement(settlementId: final id) ||
          DeleteSettlement(settlementId: final id) => (db) async => _sharing(
            db,
            (await findSharedEntry(db, id))?.pairId,
          ),
          // The others change no transaction that is of a ledger.
          EditTransaction() ||
          DeleteTransaction() ||
          Assign() ||
          Unassign() ||
          ResolveDuplicate() ||
          Unmerge() ||
          ResolveHold() ||
          RecordDebt() ||
          RecordExchange() => findLinkedPartners,
          _ => null,
        },
      );

  /// The partner in the ledger [pairId], and those whose ledger follows the
  /// transactions of the user.
  static Future<List<UserId>> _sharing(ScopedDb db, String? pairId) async => [
    if (pairId != null) ?(await findPartner(db, pairId))?.id,
    ...await findLinkedPartners(db),
  ];

  /// After a joint payer has deleted a record: the transaction of the user is
  /// not for it any more, see [SharedLedger.settle].
  Future<void> settleShared(UserId userId) => _store.transaction(
    userId,
    (db) async {
      await _ledger.settle(db);
    },
    isCommand: false,
    ip: null,
  );

  /// What [request] would do as a command. Nothing of it stays (D-10).
  Future<ImportPreview> previewImport(AuthContext ctx, ImportRequest request) =>
      _import(
        ctx,
        () => _store.trial(
          ctx.userId,
          (db) async {
            await _checkSession(db, ctx);

            return _handlers.previewImport(db, request);
          },
          sessionId: ctx.sessionId,
          ip: ctx.ip,
        ),
      );

  /// A statement takes seconds: the ones above the limit wait in their order
  /// without a connection. The second one of a user is refused.
  Future<T> _import<T>(AuthContext ctx, Future<T> Function() run) async {
    if (!_importing.add(ctx.userId)) {
      throw const DomainError(DomainErrorCode.loginBusy);
    }

    try {
      return await _imports.run(run);
    } finally {
      _importing.remove(ctx.userId);
    }
  }

  /// It may have ended while the request waited for the lock.
  static Future<void> _checkSession(ScopedDb db, AuthContext ctx) async {
    if (!await db.isSessionOpen(ctx.sessionId)) throw const SessionTerminated();
  }
}
