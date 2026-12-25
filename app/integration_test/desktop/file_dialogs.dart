import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as p;

import '../../test/import/file_access_contract.dart';

/// The dialogs of the system over a directory of the test.
class FileDialogs extends FilePickerPlatform implements FileUser {
  FileDialogs._(this._was);

  factory FileDialogs.install() =>
      FilePickerPlatform.instance = FileDialogs._(FilePickerPlatform.instance);

  final FilePickerPlatform _was;
  final _directory = Directory.systemTemp.createTempSync('file_dialogs');
  File? _chosen;
  var _isCancelling = false;

  File _file(String name) => File(p.join(_directory.path, name));

  void remove() {
    FilePickerPlatform.instance = _was;
    _directory.deleteSync(recursive: true);
  }

  @override
  void choose(String name, List<int> bytes) =>
      _chosen = _file(name)..writeAsBytesSync(bytes);

  @override
  void cancel() => _isCancelling = true;

  @override
  List<int>? savedAs(String name) {
    final file = _file(name);

    return file.existsSync() ? file.readAsBytesSync() : null;
  }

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
  }) async => switch (_chosen) {
    final file?
        when !_isCancelling &&
            allowedExtensions!.contains(p.extension(file.path).substring(1)) =>
      _ChosenFile(file),
    _ => null,
  };

  @override
  Future<Uri?> saveFile({
    required String fileName,
    required Uint8List bytes,
    required String mimeType,
    String? dialogTitle,
    String? initialDirectory,
    List<String>? allowedExtensions,
    void Function(FilePickerStatus)? onFileSaving,
    DarwinOptions darwinOptions = const DarwinOptions(),
    WindowsOptions windowsOptions = const WindowsOptions(),
    LinuxOptions linuxOptions = const LinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) async {
    if (_isCancelling) return null;

    return (_file(fileName)..writeAsBytesSync(bytes)).uri;
  }
}

final class _ChosenFile extends PlatformFile {
  _ChosenFile(this._file);

  final File _file;

  @override
  String get name => p.basename(_file.path);

  @override
  Uri get uri => _file.uri;

  /// Nobody asks for the rest.
  @override
  Object? noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);

  @override
  int? lengthSync() => _file.lengthSync();

  /// Not every source tells it.
  @override
  Future<int?> length() async => null;

  @override
  Future<Uint8List> readAsBytes() => _file.readAsBytes();

  @override
  Stream<Uint8List> readAsByteStream() =>
      _file.openRead().map(Uint8List.fromList);
}
