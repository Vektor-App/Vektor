/// The capture of notifications, which has an engine of its own on Android and
/// uses the same session.
abstract interface class CaptureControl {
  /// Completes when it uses nothing of the session any more. It stays so until
  /// [resume].
  Future<void> pause();

  /// It opens the session of now, and takes what has come meanwhile.
  void resume();
}
