@TestOn('vm')
library;

import 'package:file_picker_platform_interface/file_picker_platform_interface.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vektor_app/src/import/file_access.dart';

/// Keeps a copy of a picked file until it is told to delete it.
class _Phone extends FilePickerPlatform {
  final Uint8List content = Uint8List(10);
  var copies = 0;

  @override
  Future<PlatformFile?> pickFile({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    void Function(FilePickerStatus)? onFileLoading,
    int compressionQuality = 0,
    AndroidOptions androidOptions = const AndroidOptions(),
    DarwinOptions darwinOptions = const DarwinOptions(),
    WindowsOptions windowsOptions = const WindowsOptions(),
    LinuxOptions linuxOptions = const LinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) async {
    copies++;

    return _File(this);
  }

  @override
  Future<void> clearTemporaryFiles() async => copies = 0;
}

base class _File extends PlatformFile {
  _File(this._phone);

  final _Phone _phone;

  @override
  String get name => 'bank.json';

  @override
  Uri get uri => Uri.file('/cache/file_picker/bank.json');

  @override
  int? lengthSync() => _phone.content.length;

  @override
  Future<int?> length() async => _phone.content.length;

  @override
  Future<Uint8List> readAsBytes() async => _phone.content;

  @override
  Stream<Uint8List> readAsByteStream() => Stream.value(_phone.content);

  @override
  Object? noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late _Phone phone;
  const files = PlatformFileAccess();

  setUp(() {
    final before = FilePickerPlatform.instance;
    FilePickerPlatform.instance = phone = _Phone();
    addTearDown(() {
      FilePickerPlatform.instance = before;
      debugDefaultTargetPlatformOverride = null;
    });
  });

  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    group('on ${platform.name} nothing of a file is left', () {
      setUp(() => debugDefaultTargetPlatformOverride = platform);

      test('after the reading', () async {
        final file = await files.pick(const ['json']);
        expect(phone.copies, 1);

        expect(await file!.read(maxBytes: 10), phone.content);
        expect(phone.copies, 0);
      });

      test('when it is too large', () async {
        final file = await files.pick(const ['json']);

        await expectLater(
          file!.read(maxBytes: 9),
          throwsA(isA<FileTooLarge>()),
        );
        expect(phone.copies, 0);
      });

      test('when it is not read', () async {
        final file = await files.pick(const ['json']);

        await file!.discard();
        expect(phone.copies, 0);
      });

      test('after a session', () async {
        await files.pick(const ['json']);

        await files.deleteCopies();
        expect(phone.copies, 0);
      });
    });
  }

  for (final platform in [
    TargetPlatform.macOS,
    TargetPlatform.windows,
    TargetPlatform.linux,
  ]) {
    test('on ${platform.name} the file itself is read', () async {
      debugDefaultTargetPlatformOverride = platform;
      final file = await files.pick(const ['json']);

      await file!.read(maxBytes: 10);
      expect(phone.copies, 1);
    });
  }
}
