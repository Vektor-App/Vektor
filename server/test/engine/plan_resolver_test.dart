import 'package:test/test.dart';
import 'package:vektor_core/vektor_core.dart';
import 'package:vektor_server/src/engine/plan_resolver.dart';
import 'package:vektor_server/src/engine/user_state.dart';

import '../support/user_state.dart';

/// The everyday spending of the plan on [date].
Money? _everyday(List<PlanVersion> versions, String date) {
  final plan = PlanResolver.planAt(
    state(
      planItems: [PlanItem(id: 'food', versions: versions)],
    ),
    day(date),
  );

  return (plan.items['food'] as EverydaySpending?)?.amount;
}

void main() {
  final first = added(EverydaySpending(eur(900)), from: '01-01');
  final second = changed(EverydaySpending(eur(800)), from: '03-01');
  final undo = PlanVersion(
    id: 'version',
    kind: PlanVersionKind.undo,
    effectiveFrom: day('03-01'),
  );

  test('a version takes effect on its date', () {
    expect(_everyday([first, second], '2025-12-31'), isNull);
    expect(_everyday([first, second], '02-28'), eur(900));
    expect(_everyday([first, second], '03-01'), eur(800));
  });

  test('the version with the latest date in force wins, not the last made', () {
    final rent = [
      added(EverydaySpending(eur(500)), from: '01-01'),
      changed(EverydaySpending(eur(600)), from: '04-01'),
      changed(EverydaySpending(eur(550)), from: '03-01'),
    ];

    expect(_everyday(rent, '02-28'), eur(500));
    expect(_everyday(rent, '03-31'), eur(550));
    expect(_everyday(rent, '04-01'), eur(600));

    // An undo cancels the last made one.
    expect(_everyday([...rent, undo], '03-31'), eur(500));
    expect(_everyday([...rent, undo], '04-01'), eur(600));
  });

  test('of versions with one date the last made wins', () {
    final third = changed(EverydaySpending(eur(700)), from: '03-01');

    expect(_everyday([first, second, third], '03-01'), eur(700));
  });

  test('a deletion is final, whatever was planned after its date', () {
    final deleted = PlanVersion(
      id: 'version',
      kind: PlanVersionKind.deleted,
      effectiveFrom: day('03-01'),
    );
    final planned = changed(EverydaySpending(eur(600)), from: '04-01');
    final sameDay = changed(EverydaySpending(eur(650)), from: '03-01');

    for (final versions in [
      [first, planned, deleted],
      [first, deleted, planned],
      [first, deleted, sameDay],
    ]) {
      expect(_everyday(versions, '02-28'), eur(900));
      expect(_everyday(versions, '03-01'), isNull);
      expect(_everyday(versions, '04-01'), isNull);
    }

    expect(_everyday([first, planned, deleted, undo], '04-01'), eur(600));
  });

  test('an undo cancels the last version left', () {
    expect(_everyday([first, second, undo], '04-01'), eur(900));
    expect(_everyday([first, second, undo, undo], '04-01'), isNull);
  });

  test('an archived item is not in the plan', () {
    final plan = PlanResolver.planAt(
      state(
        planItems: [
          PlanItem(id: 'food', isArchived: true, versions: [first]),
        ],
      ),
      day('04-01'),
    );

    expect(plan.items, isEmpty);
    expect(plan.schedule, isNull);
  });
}
