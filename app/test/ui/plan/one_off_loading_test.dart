import 'dart:async';

import 'package:drift/drift.dart'
    show ApplyInterceptor, QueryExecutor, QueryInterceptor;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vektor_app/main.dart';
import 'package:vektor_app/src/local/local_db.dart';
import 'package:vektor_app/src/local/time_zone.dart';
import 'package:vektor_app/src/local/user_data.dart';
import 'package:vektor_app/src/ui/plan/plan_section.dart';
import 'package:vektor_core/testing.dart';
import 'package:vektor_core/vektor_core.dart';
import 'package:vektor_sync/vektor_sync.dart';

import '../../support/fake_server.dart';

/// The changes of one period are read only after [held].
class _LateOneOffs extends QueryInterceptor {
  final held = Completer<void>();

  @override
  Future<List<Map<String, Object?>>> runSelect(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) async {
    if (statement.contains('deviations')) await held.future;

    return super.runSelect(executor, statement, args);
  }
}

void main() {
  testWidgets('the plan is there with what was changed for one period only', (
    tester,
  ) async {
    loadTimeZones();
    final eur = currencies['EUR']!;
    final clock = FakeClock(DateTime.utc(2026, 12, 24, 12));
    final late = _LateOneOffs();
    final db = LocalDb(NativeDatabase.memory().interceptWith(late), clock);
    final engine = SyncEngine(
      api: ApiClient(
        Uri.parse('https://vektor.example.org'),
        FakeServer().client,
        token: 'token',
      ),
      store: db,
      clock: clock,
      onWipe: () async {},
      onError: (error, _) => fail('$error'),
    );
    await db.load();
    await db.applyBatch(
      SyncBatch(
        rev: 1,
        hasMore: false,
        changes: const [
          Change(
            entity: 'accounts',
            id: 'card',
            op: ChangeOp.upsert,
            row: {
              'id': 'card',
              'name': 'Card',
              'type': 'everyday',
              'status': 'active',
            },
          ),
        ],
        feed: FeedView(
          rev: 1,
          computedFor: LocalDate(2026, 12, 24),
          current: const CurrentPeriodView(),
          canSpend: CanSpendView(untilPayout: Money(70000, eur)),
        ),
      ),
    );

    Future<void> read() async {
      for (var i = 0; i < 5; i++) {
        await tester.runAsync(pumpEventQueue);
        await tester.pump();
      }
    }

    await tester.pumpWidget(
      VektorApp(
        locale: const Locale('en'),
        themeMode: ThemeMode.light,
        home: Scaffold(
          body: PlanSection(
            data: UserData(db, engine, clock, SeededRandomSource(1)),
            currency: eur,
            timeZone: 'Europe/Berlin',
          ),
        ),
      ),
    );
    await read();
    expect(find.text('Plan'), findsOneWidget);
    expect(find.text('Everyday spending'), findsNothing);

    late.held.complete();
    await read();
    expect(find.text('Everyday spending'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    var isClosed = false;
    unawaited(db.close().whenComplete(() => isClosed = true));
    while (!isClosed) {
      await tester.runAsync(pumpEventQueue);
      await tester.pump(const Duration(milliseconds: 50));
    }
  });
}
