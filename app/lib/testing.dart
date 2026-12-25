/// Doubles of the boundaries, for the tests.
library;

import 'dart:async';
import 'dart:typed_data';

import 'src/capture/notification_channel.dart';
import 'src/import/pdf_reader.dart';

export 'src/capture/notification_channel.dart';

/// A phone in memory, with the rules of the Android side.
class FakeNotificationChannel implements NotificationChannel {
  FakeNotificationChannel({this.apps = const []});

  /// By name.
  final List<AppInfo> apps;

  final _inbox = <RawNotification>[];
  final _access = StreamController<bool>.broadcast();
  final _caught = StreamController<void>();
  var _isGranted = false;
  var _watched = const <String>[];
  SilenceConfig? silenceConfig;

  /// How often the user was sent to the settings.
  var openedSettings = 0;

  List<String> get watchedPackages => _watched;

  /// The user changes it in the settings and comes back.
  void setAccess({required bool isGranted}) {
    _isGranted = isGranted;
    _access.add(isGranted);
  }

  /// An app shows it.
  void post(RawNotification notification) {
    final RawNotification(:package, :key, :text, :postedAt) = notification;
    final isRepeated = _inbox.any(
      (other) =>
          other.package == package &&
          other.key == key &&
          other.text == text &&
          other.postedAt == postedAt,
    );
    if (!_isGranted || !_watched.contains(package) || isRepeated) return;

    _inbox.add(notification);
    _caught.add(null);
  }

  @override
  late final Stream<void> caught = _caught.stream;

  @override
  late final Stream<bool> accessGranted = Stream.multi((listener) {
    listener.add(_isGranted);
    final changes = _access.stream.listen(listener.add);
    listener.onCancel = changes.cancel;
  });

  @override
  Stream<RawNotification> drain() async* {
    while (_inbox.isNotEmpty) {
      final notification = _inbox.first;
      yield notification;
      _inbox.remove(notification);
    }
  }

  @override
  Future<bool> isAccessGranted() async => _isGranted;

  @override
  Future<void> openAccessSettings() async => openedSettings++;

  @override
  Future<List<AppInfo>> listApps() async => apps;

  @override
  Future<void> setWatchedPackages(List<String> packages) async {
    _watched = [...packages];
    _inbox.removeWhere((other) => !packages.contains(other.package));
  }

  @override
  Future<void> setSilenceConfig(SilenceConfig config) async =>
      silenceConfig = config;
}

/// Knows only the files that it is given.
class FakePdfReader implements PdfReader {
  const FakePdfReader(this._files);

  final List<({Uint8List bytes, String? password, PdfDoc doc})> _files;

  @override
  Future<PdfDoc> open(Uint8List bytes, {String? password}) async {
    for (final file in _files) {
      if (!_isSame(file.bytes, bytes)) continue;
      if (file.password != null && file.password != password) {
        throw const WrongPassword();
      }

      return file.doc;
    }

    throw const Unreadable(UnreadableReason.damaged);
  }

  static bool _isSame(Uint8List a, Uint8List b) {
    if (a.length != b.length) return false;

    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }

    return true;
  }
}
