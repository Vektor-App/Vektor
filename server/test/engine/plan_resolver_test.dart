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
    kind: PlanVersionKind.undo,
    effectiveFrom: day('03-01'),
  );

  test('a version takes effect on its date', () {
    expect(_everyday([first, second], '2025-12-31'), isNull);
    expect(_everyday([first, second], '02-28'), eur(900));
    expect(_everyday([first, second], '03-01'), eur(800));
  });

  test('the version made last wins over one with a later date', () {
    final third = changed(EverydaySpending(eur(700)), from: '02-01');

    expect(_everyday([first, second, third], '04-01'), eur(700));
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
