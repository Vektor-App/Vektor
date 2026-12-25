import 'package:flutter_test/flutter_test.dart';
import 'package:vektor_app/src/local/deviation.dart';
import 'package:vektor_app/src/local/period.dart';
import 'package:vektor_app/src/ui/plan/one_offs.dart';
import 'package:vektor_core/vektor_core.dart';

void main() {
  test('S-11 the last period that has moved an event counts, in whatever order '
      'the periods come', () {
    final gift = ItemRef('gift', LocalDate(2026, 12, 2));
    Period period(String id, LocalDate start, LocalDate? end) => (
      id: id,
      start: start,
      end: end,
      closedAt: null,
      payoutId: null,
      allocation: const [],
    );
    Deviation move(String periodId, LocalDate day) => (
      periodId: periodId,
      item: gift,
      change: MoveDate(day),
      reason: null,
      isCut: false,
    );
    final periods = [
      period('open', LocalDate(2026, 12, 15), null),
      period('closed', LocalDate(2026, 11, 15), LocalDate(2026, 12, 15)),
    ];
    final moves = [
      move('open', LocalDate(2026, 12, 28)),
      move('closed', LocalDate(2026, 12, 20)),
    ];

    for (final periods in [periods, periods.reversed.toList()]) {
      expect(
        OneOffs(periods, const [], moves, const []).dayOf(gift),
        LocalDate(2026, 12, 28),
      );
    }
  });
}
