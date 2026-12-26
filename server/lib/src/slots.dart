import 'dart:async';
import 'dart:collection';

import 'package:vektor_core/vektor_core.dart';

/// Runs only [_count] at once. The others wait in their order, no longer than
/// [_wait], and only [_maxWaiting] of the limited ones, else they get
/// `loginBusy`.
class Slots {
  Slots(this._count, {this._wait, this._maxWaiting});

  final int _count;
  final Duration? _wait;
  final int? _maxWaiting;
  final _waiting = Queue<Completer<void>>();
  int _running = 0;
  int _limited = 0;

  static const _busy = DomainError(DomainErrorCode.loginBusy);

  bool get isIdle => _running == 0;

  Future<T> run<T>(Future<T> Function() run, {bool isLimited = true}) async {
    if (_running < _count) {
      _running++;
    } else if (isLimited) {
      if (_limited == _maxWaiting) throw _busy;

      _limited++;
      await _takeTurn().whenComplete(() => _limited--);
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
    final slot = Completer<void>();
    _waiting.add(slot);
    if (_wait == null) return slot.future;

    await slot.future.timeout(
      _wait,
      onTimeout: () {
        _waiting.remove(slot);
        throw _busy;
      },
    );
  }
}
