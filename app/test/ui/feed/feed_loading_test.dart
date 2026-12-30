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
import 'package:vektor_app/src/ui/feed/feed_section.dart';
import 'package:vektor_core/testing.dart';
import 'package:vektor_core/vektor_core.dart';
import 'package:vektor_sync/vektor_sync.dart';

import '../../support/fake_server.dart';

/// The feed is read only after [held].
class _LateFeed extends QueryInterceptor {
  final held = Completer<void>();

  @override
  Future<List<Map<String, Object?>>> runSelect(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) async {
    if (statement.contains('feed_cache')) await held.future;

    return super.runSelect(executor, statement, args);
  }
}

void main() {
  testWidgets('accounts that are read before the feed: it is loading', (
    tester,
  ) async {
    loadTimeZones();
    final eur = currencies['EUR']!;
    final clock = FakeClock(DateTime.utc(2026, 12, 24, 12));
    final late = _LateFeed();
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
              'currency_role': 'primary',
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
          body: FeedSection(
            data: UserData(db, engine, clock, SeededRandomSource(1)),
            currency: eur,
            timeZone: 'Europe/Berlin',
            onReview: () {},
          ),
        ),
      ),
    );
    await read();
    expect(find.text('Loading your data'), findsOneWidget);
    expect(find.text('The numbers cannot be calculated'), findsNothing);

    late.held.complete();
    await read();
    expect(find.text('700.00'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    var isClosed = false;
    unawaited(db.close().whenComplete(() => isClosed = true));
    while (!isClosed) {
      await tester.runAsync(pumpEventQueue);
      await tester.pump(const Duration(milliseconds: 50));
    }
  });
}
