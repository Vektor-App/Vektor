import 'dart:async';

import 'package:test/test.dart';
import 'package:vektor_core/vektor_core.dart';
import 'package:vektor_server/src/slots.dart';

void main() {
  test('the ones that wait go in their order, one that failed gives its slot '
      'back, one over the limit is refused', () async {
    final slots = Slots(1, maxWaiting: 2);
    final end = Completer<void>();
    final order = <int>[];

    final running = slots.run(() async {
      await end.future;
      throw const FormatException();
    });
    final waiting = [
      for (var i = 0; i < 2; i++) slots.run(() async => order.add(i)),
    ];
    await expectLater(
      slots.run(() async => order.add(2)),
      throwsA(
        isA<DomainError>().having(
          (error) => error.code,
          'code',
          DomainErrorCode.loginBusy,
        ),
      ),
    );
    end.complete();

    await expectLater(running, throwsFormatException);
    await waiting.wait;
    expect(order, [0, 1]);
    expect(slots.isIdle, isTrue);
  });

  test('one that has got its slot does not wait any more, while the slot is '
      'still taken', () async {
    final slots = Slots(1, maxWaiting: 1);
    final ends = [for (var i = 0; i < 3; i++) Completer<void>()];
    final second = Completer<void>();

    final sent = [
      slots.run(() => ends[0].future),
      slots.run(() {
        second.complete();

        return ends[1].future;
      }),
    ];
    ends[0].complete();
    await second.future;

    sent.add(slots.run(() => ends[2].future));
    ends[1].complete();
    ends[2].complete();

    await expectLater(sent.wait, completes);
  });
}
