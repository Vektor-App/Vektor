import 'package:vektor_core/vektor_core.dart';

import '../limits.dart';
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
  'counterparties': Entity.counterparties,
  'debtRecords': Entity.debtRecords,
  'exchanges': Entity.exchanges,
  'pairs': Entity.pairs,
  'sharedExpenses': Entity.sharedExpenses,
  'settlements': Entity.settlements,
  'sharedHistory': Entity.sharedHistory,
  'scenarios': null,
};

/// What the app needs to follow the server. It says nothing about the data.
const _internal = {'recorded_rev', 'command_id'};

/// All data of a user as the content of one JSON file.
class Exporter {
  const Exporter(this._clock);

  final Clock _clock;

  /// The rows are those of a new device, only what `ReplicaCodec` lets out,
  /// without [_internal].
  Future<Map<String, Object?>> export(ScopedDb db) async {
    // In pages: other requests are answered between them.
    final changes = <Change>[];
    var page = await ChangeLog.since(db, 0, maxSyncChanges);
    changes.addAll(page.changes);

    while (page.hasMore) {
      page = await ChangeLog.since(db, page.rev, maxSyncChanges);
      changes.addAll(page.changes);
    }

    return {
      'formatVersion': 1,
      'exportedAt': _clock.now().toIso8601String(),
      for (final MapEntry(key: name, value: entity) in _lists.entries)
        name: [
          for (final change in changes)
            if (change.entity == entity?.table)
              if (change.row case final row?)
                {
                  for (final MapEntry(:key, :value) in row.entries)
                    if (!_internal.contains(key)) key: value,
                },
        ],
    };
  }
}
