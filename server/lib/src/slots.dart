import 'dart:async';
import 'dart:collection';

import 'package:vektor_core/vektor_core.dart';

/// Runs only [_count] at once. The others wait in their order, only
/// [_maxWaiting] of them and no longer than [_wait], else they get `loginBusy`.
class Slots {
  Slots(this._count, {this._wait, this._maxWaiting});

  final int _count;
  final Duration? _wait;
  final int? _maxWaiting;
  final _waiting = Queue<Completer<void>>();
  int _running = 0;

  bool get isIdle => _running == 0;

  Future<T> run<T>(Future<T> Function() run) async {
    if (_running < _count) {
      _running++;
    } else {
      await _takeTurn();
    }

    try {
      return await run();
    } finally {
      // The slot goes to the next one in the queue.
      if (_waiting.isEmpty) {
        _running--;
      } else {
        _waiting.removeFirst().complete();
      }
    }
  }

  Future<void> _takeTurn() async {
    const busy = DomainError(DomainErrorCode.loginBusy);
    if (_waiting.length == _maxWaiting) throw busy;

    final slot = Completer<void>();
    _waiting.add(slot);
    if (_wait == null) return slot.future;

    await slot.future.timeout(
      _wait,
      onTimeout: () {
        _waiting.remove(slot);
        throw busy;
      },
    );
  }
}
