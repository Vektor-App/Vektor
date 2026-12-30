import 'dart:async';

/// One run of a background task that can be stopped.
class Job<T> {
  Job._(Future<void>? previous, Future<T> Function(Job<T> job) body) {
    done = _run(previous, body);
  }

  /// Returns [last] while it is active. Else starts a new job, which waits until
  /// [last] has finished its last step.
  factory Job.start(Job<T>? last, Future<T> Function(Job<T> job) body) =>
      last != null && last.isActive ? last : Job._(last?.settled, body);

  late final Future<T> done;
  Completer<void> _wait = Completer();
  var _isPaused = false;

  /// False from [stop] on, also while the last step is still running.
  bool get isActive => _isActive;
  bool _isActive = true;

  /// Completes with [done], but never with an error.
  Future<void> get settled => done.then((_) {}, onError: (_) {});

  /// Completes when the job is stopped. Every wait gets a future of its own:
  /// one for the whole job would collect the listeners of all of them.
  Future<void> untilStop() {
    _wait = Completer();
    if (!_isActive) _wait.complete();

    return _wait.future;
  }

  Future<void> pause(Duration duration) async {
    final stopped = untilStop();
    final timer = Timer(duration, _endWait);
    _isPaused = true;
    await stopped;
    _isPaused = false;
    timer.cancel();
  }

  /// Ends the current [pause], if there is one.
  void skipPause() {
    if (_isPaused) _endWait();
  }

  void stop() {
    _isActive = false;
    _endWait();
  }

  void _endWait() {
    if (!_wait.isCompleted) _wait.complete();
  }

  Future<T> _run(
    Future<void>? previous,
    Future<T> Function(Job<T> job) body,
  ) async {
    await previous;

    try {
      return await body(this);
    } finally {
      _isActive = false;
    }
  }
}
