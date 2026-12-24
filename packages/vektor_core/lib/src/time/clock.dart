abstract interface class Clock {
  /// The current moment, in UTC.
  DateTime now();
}

class SystemClock implements Clock {
  const SystemClock();

  @override
  DateTime now() => DateTime.timestamp();
}
