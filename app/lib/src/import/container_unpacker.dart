import 'dart:typed_data';

import '../parse/parse_runner.dart';
import 'pdf_reader.dart';
import 'signed_file.dart';
import 'unpack_task.dart';

/// The files that were in a statement, the outer one first.
class Unpacked {
  const Unpacked(this.files, this.signature);

  final List<UnpackedFile> files;
  final SignatureCheck signature;
}

sealed class UnpackedFile {
  const UnpackedFile(this.name);

  /// Null for the file that the user has chosen.
  final String? name;
}

class PlainFile extends UnpackedFile {
  const PlainFile(super.name, this.bytes);

  final Uint8List bytes;
}

class PdfFile extends UnpackedFile {
  const PdfFile(super.name, this.pages);

  final List<PdfPage> pages;
}

/// Takes a statement out of a signed container and of a PDF, on the device.
class ContainerUnpacker {
  const ContainerUnpacker(this._runner, {this._timeout = unpackTimeout});

  final ParseRunner _runner;
  final Duration _timeout;

  static const unpackTimeout = Duration(seconds: 30);

  /// Throws [WrongPassword] and [Unreadable]. The [password] is not kept.
  Future<Unpacked> unpack(Uint8List bytes, {String? password}) async {
    if (bytes.length > maxStatementBytes) {
      throw const Unreadable(UnreadableReason.tooLarge);
    }

    try {
      return await _runner.run(UnpackTask(bytes, password), _timeout);
    } on ParseTimeout {
      throw const Unreadable(UnreadableReason.timeout);
    } on ParseFailed {
      throw const Unreadable(UnreadableReason.failed);
    }
  }
}
