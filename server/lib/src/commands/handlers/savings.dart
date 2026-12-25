import 'package:vektor_core/vektor_core.dart';

import '../../engine/savings_ledger.dart';
import '../../engine/state_loader.dart';
import '../../engine/user_state.dart';
import '../../ledger/savings_move.dart';
import '../../ledger/transfer_rules.dart';
import '../../store/plan_store.dart' show archivePlanItem;
import '../../store/savings_store.dart' as store;
import '../../store/scoped_db.dart';
import '../command_handler.dart';

class SavingsHandler implements CommandHandler {
  SavingsHandler(this._clock, this._random)
    : _move = SavingsMove(_clock, _random);

  final Clock _clock;
  final RandomSource _random;
  final SavingsMove _move;

  @override
  Future<Object?> handle(ScopedDb db, Command command) async {
    if (command is DeleteTransferRule) return _deleteRule(db, command);

    final state = await StateLoader.load(db);
    // Without the currency and the time zone there is nothing to refer to.
    if (state == null) throw const DomainError(DomainErrorCode.notFound);

    return switch (command) {
      SaveTransferRule() => _saveRule(db, state, command),
      ArchiveGoal() => _archive(db, state, command),
      _ => throw ArgumentError.value(command, 'command'),
    };
  }

  Future<Object?> _saveRule(
    ScopedDb db,
    UserState state,
    SaveTransferRule command,
  ) async {
    final SaveTransferRule(
      :ruleId,
      :toAccountId,
      :fromAccountId,
      :amount,
      :target,
    ) = command;
    final rules = await store.loadTransferRules(db, state.currency);
    final today = state.timeZone.dateOf(_clock.now());
    final account = SavingsLedger.accountOf(state, target, today);
    bool isUsable(String id) =>
        state.activeAccounts.any((account) => account.id == id);

    if (account == null ||
        !isUsable(toAccountId) ||
        fromAccountId != null && !isUsable(fromAccountId) ||
        ruleId != null && !rules.any((stored) => stored.id == ruleId)) {
      throw const DomainError(DomainErrorCode.notFound);
    }

    if (account != toAccountId) {
      throw DomainError.invalidPayload('payload.toAccountId');
    }

    if (fromAccountId == toAccountId) {
      throw DomainError.invalidPayload('payload.fromAccountId');
    }

    if (amount.currency != state.currency) {
      throw DomainError.invalidPayload('payload.amount');
    }

    final same = rules
        .where(
          (stored) =>
              stored.id != ruleId &&
              stored.rule.toAccountId == toAccountId &&
              stored.rule.fromAccountId == fromAccountId &&
              stored.rule.amount.minor == amount.minor,
        )
        .firstOrNull;

    // Two rules for one transfer: the second would never be applied.
    if (same != null) {
      if (ruleId == null && same.rule.target == target) {
        return {'ruleId': same.id};
      }

      throw DomainError.invalidPayload('payload.amount');
    }

    final id = ruleId ?? _random.uuid();
    await store.saveTransferRule(
      db,
      id,
      TransferRule(
        toAccountId: toAccountId,
        fromAccountId: fromAccountId,
        amount: amount,
        target: target,
      ),
    );

    return {'ruleId': id};
  }

  Future<Object?> _deleteRule(ScopedDb db, DeleteTransferRule command) async {
    if (!await store.deleteTransferRule(db, command.ruleId)) {
      throw const DomainError(DomainErrorCode.notFound);
    }

    return null;
  }

  Future<Object?> _archive(
    ScopedDb db,
    UserState state,
    ArchiveGoal command,
  ) async {
    final ArchiveGoal(:goalId, :moveTo) = command;
    final item = state.planItems
        .where(
          (item) =>
              item.id == goalId &&
              !item.isArchived &&
              item.made.isNotEmpty &&
              item.deletedFrom == null,
        )
        .firstOrNull;
    if (item == null) throw const DomainError(DomainErrorCode.notFound);

    if (item.made.first.data is! Goal) {
      throw const DomainError(DomainErrorCode.itemNotDeletable);
    }

    await _move.empty(db, state, goalId, moveTo);
    await archivePlanItem(db, goalId, at: _clock.now());

    return null;
  }
}
