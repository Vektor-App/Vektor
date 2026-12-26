import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';

/// The files of the user, which only the user chooses.
abstract interface class FileAccess {
  /// Only files with one of these [extensions]. Null when the user has chosen
  /// none.
  Future<PickedFile?> pick(List<String> extensions);

  /// The user chooses where. False when the user does not want to; a browser
  /// does not tell.
  Future<bool> save(String name, Stream<List<int>> bytes);

  /// What the system has kept of the files that were picked.
  Future<void> deleteCopies();
}

abstract interface class PickedFile {
  String get name;

  /// Throws [FileTooLarge]. Only once: the copy of the system is deleted then.
  Future<Uint8List> read({required int maxBytes});

  /// Instead of [read]: deletes the copy.
  Future<void> discard();
}

class FileTooLarge implements Exception {
  const FileTooLarge();

  @override
  String toString() => 'FileTooLarge';
}

class PlatformFileAccess implements FileAccess {
  const PlatformFileAccess();

  @override
  Future<PickedFile?> pick(List<String> extensions) async {
    final file = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: extensions,
    );

    return file == null ? null : _PlatformPickedFile(file, deleteCopies);
  }

  @override
  Future<bool> save(String name, Stream<List<int>> bytes) async {
    final all = await bytes.fold(
      BytesBuilder(copy: false),
      (all, chunk) => all..add(chunk),
    );
    final place = await FilePicker.saveFile(
      fileName: name,
      bytes: all.takeBytes(),
    );

    return kIsWeb || place != null;
  }

  /// Android copies a picked file into the cache of the app, iOS into its
  /// temporary directory. The others give the file itself.
  @override
  Future<void> deleteCopies() async {
    if (!kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.android ||
            defaultTargetPlatform == TargetPlatform.iOS)) {
      await FilePicker.clearTemporaryFiles();
    }
  }
}

class _PlatformPickedFile implements PickedFile {
  const _PlatformPickedFile(this._file, this._deleteCopies);

  final PlatformFile _file;
  final Future<void> Function() _deleteCopies;

  @override
  String get name => _file.name;

  @override
  Future<void> discard() => _deleteCopies();

  @override
  Future<Uint8List> read({required int maxBytes}) async {
    try {
      return await _read(maxBytes);
    } finally {
      await _deleteCopies();
    }
  }

  Future<Uint8List> _read(int maxBytes) async {
    final length = await _file.length();
    if (length != null && length > maxBytes) throw const FileTooLarge();

    // The policy of the page lets it read no stream of a file.
    if (kIsWeb) return _file.readAsBytes();

    final all = BytesBuilder(copy: false);
    await for (final chunk in _file.readAsByteStream()) {
      all.add(chunk);
      // Not every source knows the length before.
      if (all.length > maxBytes) throw const FileTooLarge();
    }

    return all.takeBytes();
  }
}
