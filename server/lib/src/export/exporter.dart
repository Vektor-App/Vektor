import 'package:vektor_core/vektor_core.dart';

import '../store/change_log.dart';
import '../store/scoped_db.dart';

/// The lists of UC-25.6 by their names in the file. Null: the data of a module
/// that the server does not have yet.
const _lists = {
  'settings': Entity.users,
  'accounts': Entity.accounts,
  'balanceSnapshots': Entity.balanceSnapshots,
  'transactions': Entity.transactions,
  'transactionHistory': Entity.transactionHistory,
  'transfers': Entity.transfers,
  'reviewItems': Entity.reviewItems,
  'imports': Entity.imports,
  'templates': Entity.templates,
  'notificationSources': Entity.notificationSources,
  'transferRules': Entity.transferRules,
  'planItems': Entity.planItems,
  'planVersions': Entity.planVersions,
  'periods': Entity.periods,
  'payouts': Entity.payouts,
  'itemMarks': Entity.itemMarks,
  'deviations': Entity.deviations,
  'reserveEntries': Entity.reserveEntries,
  'savingsEvents': Entity.savingsEvents,
  'counterparties': null,
  'debtRecords': null,
  'exchanges': null,
  'pairs': null,
  'sharedExpenses': null,
  'settlements': null,
  'sharedHistory': null,
  'scenarios': null,
};

/// All data of a user as the content of one JSON file.
class Exporter {
  const Exporter(this._clock);

  final Clock _clock;

  /// The rows are those of a new device: only what `ReplicaCodec` lets out.
  Future<Map<String, Object?>> export(ScopedDb db) async {
    final all = await ChangeLog.since(db, 0, _noLimit);

    return {
      'formatVersion': 1,
      'exportedAt': _clock.now().toIso8601String(),
      for (final MapEntry(key: name, value: entity) in _lists.entries)
        name: [
          for (final change in all.changes)
            if (change.entity == entity?.table) ?change.row,
        ],
    };
  }

  static const _noLimit = 1 << 40;
}
