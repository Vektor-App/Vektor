/// Doubles of the boundaries, for the tests.
library;

import 'dart:async';
import 'dart:typed_data';

import 'src/capture/notification_channel.dart';
import 'src/import/file_access.dart';
import 'src/import/pdf_reader.dart';

export 'src/capture/notification_channel.dart';
export 'src/import/file_access.dart';

/// A phone in memory, with the rules of the Android side.
class FakeNotificationChannel implements NotificationChannel {
  FakeNotificationChannel({this.apps = const []});

  /// By name.
  List<AppInfo> apps;

  final _inbox = <RawNotification>[];
  final _access = StreamController<bool>.broadcast();
  final _caught = StreamController<void>.broadcast();
  var _isGranted = false;
  var _watched = const <String>[];
  SilenceConfig? silenceConfig;

  /// How often the user was sent to the settings.
  var openedSettings = 0;
  var openedAppSettings = 0;

  List<String> get watchedPackages => _watched;

  /// How many notifications of an app are shown, by the package, also of those
  /// that are not read.
  var _shown = const <String, int>{};
  final _keys = <String>{};
  final _shownChanges = StreamController<void>.broadcast();

  /// The user comes back from the list of the notifications.
  void setShown(Map<String, int> counts) {
    _shown = counts;
    _shownChanges.add(null);
  }

  /// Runs before the list changes.
  void Function(List<String> packages)? onWatched;

  /// Once, instead of the next change of the list.
  Exception? watchedError;

  /// The user changes it in the settings and comes back.
  void setAccess({required bool isGranted}) {
    _isGranted = isGranted;
    _access.add(isGranted);
  }

  /// Everything was taken.
  bool get isEmpty => _inbox.isEmpty;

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
    if (_keys.add('$package $key')) {
      setShown({..._shown, package: (_shown[package] ?? 0) + 1});
    }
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
  Future<Map<String, int>> countShown() async => _isGranted
      ? {
          for (final MapEntry(:key, :value) in _shown.entries)
            if (_watched.contains(key)) key: value,
        }
      : const {};

  @override
  late final Stream<Map<String, int>> shownCounts = Stream.multi((listener) {
    Future<void> check() async => listener.add(await countShown());

    unawaited(check());
    final changes = _shownChanges.stream.listen((_) => check());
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
  Future<void> openAppSettings() async => openedAppSettings++;

  @override
  Future<List<AppInfo>> listApps() async => apps;

  @override
  Stream<List<AppInfo>> watchApps() => atEveryReturn(listApps);

  @override
  late final Stream<List<AppInfo>> installedApps = watchApps();

  @override
  Future<void> setWatchedPackages(List<String> packages) async {
    if (watchedError case final error?) {
      watchedError = null;
      throw error;
    }

    onWatched?.call(packages);
    _watched = [...packages];
    _inbox.removeWhere((other) => !packages.contains(other.package));
  }

  /// Instead of [clear].
  Exception? clearError;

  @override
  Future<void> clear() async {
    if (clearError case final error?) throw error;

    _inbox.clear();
  }

  @override
  Future<void> setSilenceConfig(SilenceConfig config) async =>
      silenceConfig = config;
}

/// The user chooses [next] and saves everything, until [isCancelling].
class FakeFileAccess implements FileAccess {
  ({String name, List<int> bytes})? next;
  var isCancelling = false;

  /// Instead of the next answer.
  Exception? error;

  /// By name.
  final saved = <String, List<int>>{};

  /// How many times [deleteCopies] was called.
  var deletions = 0;

  /// Of the picked files that were neither read nor discarded.
  var copies = 0;

  /// The dialog stays open until it completes.
  Future<void>? held;

  @override
  Future<PickedFile?> pick(List<String> extensions) async {
    if (error case final error?) throw error;

    await held;

    return switch (next) {
      (:final name, :final bytes)
          when !isCancelling &&
              extensions.any((end) => name.endsWith('.$end')) =>
        _FakePickedFile(this, name, Uint8List.fromList(bytes)),
      _ => null,
    };
  }

  @override
  Future<bool> save(String name, Stream<List<int>> bytes) async {
    if (error case final error?) throw error;
    if (isCancelling) return false;

    saved[name] = [...await bytes.expand((chunk) => chunk).toList()];

    return true;
  }

  @override
  Future<void> deleteCopies() async {
    await held;
    deletions++;
    copies = 0;
  }
}

class _FakePickedFile implements PickedFile {
  _FakePickedFile(this._files, this.name, this._bytes) {
    _files.copies++;
  }

  final FakeFileAccess _files;

  @override
  final String name;
  final Uint8List _bytes;

  @override
  Future<Uint8List> read({required int maxBytes}) async {
    await discard();

    return _bytes.length > maxBytes ? throw const FileTooLarge() : _bytes;
  }

  @override
  Future<void> discard() async => _files.copies = 0;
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
