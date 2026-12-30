import 'package:drift/native.dart';
import 'package:test/test.dart';
import 'package:vektor_app/src/local/local_db.dart';
import 'package:vektor_app/src/local/plan_row.dart';
import 'package:vektor_core/testing.dart';
import 'package:vektor_core/vektor_core.dart';

const _line = '3f2504e0-4f89-41d3-9a0c-0305e82c3301';
const _rent = '3f2504e0-4f89-41d3-9a0c-0305e82c3302';

/// As the server sends it.
Map<String, Object?> _row(
  int seq, {
  String item = _line,
  String kind = 'changed',
  String from = '2026-12-01',
  Object? amount = 100,
  String type = 'peopleLine',
}) => {
  'id': '3f2504e0-4f89-41d3-9a0c-0305e82c34${'$seq'.padLeft(2, '0')}',
  'item_id': item,
  'seq': seq,
  'kind': kind,
  'effective_from': from,
  'reason': null,
  'data': amount == null
      ? null
      : {
          'type': type,
          'amount': {'minor': amount, 'currency': 'EUR'},
        },
  'was': null,
  'goal_dates': null,
  'created_at': '2026-12-24T09:00:00.000Z',
};

void main() {
  Future<List<PlanItem>> items(List<Map<String, Object?>> rows) async {
    final db = LocalDb(
      NativeDatabase.memory(),
      FakeClock(DateTime.utc(2026, 12, 24)),
    );
    addTearDown(db.close);
    await db.load();
    await db.applyBatch(
      SyncBatch(
        rev: 1,
        changes: [
          for (final row in rows)
            Change(
              entity: 'plan_versions',
              id: row['id']! as String,
              op: ChangeOp.upsert,
              row: row,
            ),
        ],
        hasMore: false,
      ),
    );

    return db
        .watchRows(db.planVersions, readPlanVersion)
        .map(planItemsOf)
        .first;
  }

  int? amountOn(PlanItem item, LocalDate date) => switch (item.at(date)) {
    PeopleLine(:final amount) => amount.minor,
    _ => null,
  };

  test('the versions of an item are read in their order', () async {
    final [line] = await items([
      _row(3, kind: 'undo', amount: 100),
      _row(1, kind: 'added', amount: 100),
      _row(2, amount: 200),
      _row(4, from: '2027-03-01', amount: 300),
    ]);

    expect(amountOn(line, LocalDate(2026, 11, 30)), isNull);
    expect(amountOn(line, LocalDate(2026, 12, 24)), 100);
    expect(amountOn(line, LocalDate(2027, 3, 1)), 300);
  });

  test('after its deletion an item has no content', () async {
    final [line] = await items([
      _row(1, kind: 'added'),
      _row(2, kind: 'deleted', from: '2027-01-01', amount: null),
    ]);

    expect(amountOn(line, LocalDate(2026, 12, 31)), 100);
    expect(line.contentFrom(LocalDate(2027, 1, 1)), isEmpty);
  });

  test('a kind that this version does not know is left out', () async {
    final all = await items([
      _row(1, kind: 'added'),
      _row(2, item: _rent, kind: 'added', type: 'somethingNew'),
      _row(3, item: _rent, kind: 'replaced'),
    ]);

    expect(all.map((item) => item.id), [_line]);
  });

  test('an item in the archive is known by its row', () {
    final entry = readArchivedItem({
      'id': _rent,
      'status': 'archived',
      'archived_at': '2026-12-24T09:00:00.000Z',
    });
    final rows = [
      readPlanVersion(_row(1)),
      readPlanVersion(_row(2, item: _rent)),
    ];
    final [line, rent] = planItemsOf(rows, archived: [entry.key]);

    expect(entry.value, DateTime.utc(2026, 12, 24, 9));
    expect(line.isArchived, isFalse);
    expect(rent.id, _rent);
    expect(rent.isArchived, isTrue);
    for (final status in ['active', 'paused']) {
      expect(
        () => readArchivedItem({
          'id': _rent,
          'status': status,
          'archived_at': null,
        }),
        throwsFormatException,
      );
    }
  });
}
