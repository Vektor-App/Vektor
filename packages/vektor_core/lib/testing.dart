import 'src/time/clock.dart';

export 'src/random/testing.dart';

/// Stands still until [advance] is called.
class FakeClock implements Clock {
  FakeClock(DateTime now) : _now = now.toUtc();

  DateTime _now;

  @override
  DateTime now() => _now;

  void advance(Duration duration) => _now = _now.add(duration);
}
