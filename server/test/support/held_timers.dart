import 'dart:async';

/// Timers of one [duration] that end only in [fire], so a test does not wait.
class HeldTimers {
  HeldTimers(this._duration);

  final Duration _duration;
  final _timers = <_HeldTimer>[];
  final _started = StreamController<void>.broadcast();

  int get active => _timers.where((timer) => timer.isActive).length;

  /// Runs [body] with its timers held. Others go on as usual.
  T run<T>(T Function() body) => runZoned(
    body,
    zoneSpecification: ZoneSpecification(
      createTimer: (_, parent, zone, duration, callback) {
        if (duration != _duration) {
          return parent.createTimer(zone, duration, callback);
        }

        final timer = _HeldTimer(callback);
        _timers.add(timer);
        _started.add(null);

        return timer;
      },
    ),
  );

  /// Completes when [count] timers are active.
  Future<void> waitFor(int count) async {
    if (active >= count) return;

    await _started.stream
        .firstWhere((_) => active >= count)
        .timeout(const Duration(seconds: 10));
  }

  void fire() {
    for (final timer in _timers.where((timer) => timer.isActive).toList()) {
      timer.fire();
    }
  }
}

class _HeldTimer implements Timer {
  _HeldTimer(this._callback);

  final void Function() _callback;

  @override
  bool isActive = true;

  @override
  int get tick => isActive ? 0 : 1;

  @override
  void cancel() => isActive = false;

  void fire() {
    isActive = false;
    _callback();
  }
}
