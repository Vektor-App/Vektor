import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import '../parse/parse_runner.dart';
import 'container_unpacker.dart';
import 'pdf_reader.dart';
import 'pdfium.dart';
import 'pdfium_reader.dart';
import 'signed_file.dart';

/// "20 MB" of the spec.
const maxStatementBytes = 20000000;

/// All the attachments of one statement together.
const maxUnpackedBytes = 100 * 1024 * 1024;

/// All the pages of one statement together: 10,000 lines of 200. A character
/// takes much more memory than its bytes.
const maxCharacters = 2000000;

/// A statement in an attachment of an attachment in a container, and no deeper.
const _maxDepth = 4;

/// Whether a PDF can be there. Else pdfium is not loaded: it is big.
bool canHavePdf(Uint8List bytes) => _isPdf(bytes) || SignedFile.isSigned(bytes);

/// Opens the containers one in another. The [reader] is null when there can be
/// no PDF.
Future<Unpacked> unpackStatement(
  Uint8List bytes,
  PdfReader? reader, {
  String? password,
}) async {
  final files = <UnpackedFile>[];
  var signature = SignatureCheck.none;
  var left = maxUnpackedBytes;
  var charactersLeft = maxCharacters;

  Future<void> open(String? name, Uint8List bytes, int depth) async {
    if (depth > _maxDepth) throw const Unreadable(UnreadableReason.tooLarge);

    // A signed attachment stays as it is: its signature is not that of the
    // statement.
    final signed = name == null ? SignedFile.read(bytes) : null;
    if (signed != null) {
      signature = signature.worse(signed.signature);

      return open(name, signed.content, depth + 1);
    }
    if (reader == null || !_isPdf(bytes)) {
      files.add(PlainFile(name, bytes));

      return;
    }

    final doc = await reader.open(bytes, password: password);
    files.add(PdfFile(name, doc.pages));
    for (final page in doc.pages) {
      charactersLeft -= page.runs.fold(0, (sum, run) => sum + run.text.length);
    }
    if (charactersLeft < 0) throw const Unreadable(UnreadableReason.tooLarge);

    for (final attachment in doc.attachments) {
      left -= attachment.bytes.length;
      if (left < 0) throw const Unreadable(UnreadableReason.tooLarge);

      await open(attachment.name, attachment.bytes, depth + 1);
    }
  }

  await open(null, bytes, 0);

  return Unpacked(files, signature);
}

/// The mark can come after some other bytes, but not after those of a signed
/// container: there it is of the file inside.
bool _isPdf(Uint8List bytes) =>
    !SignedFile.isSigned(bytes) &&
    latin1
        .decode(Uint8List.sublistView(bytes, 0, min(bytes.length, 1024)))
        .contains('%PDF-');

class UnpackTask extends ParseTask<Unpacked> {
  const UnpackTask(this._bytes, this._password);

  static const type = 'unpack';

  final Uint8List _bytes;
  final String? _password;

  @override
  bool get usesPdfium => canHavePdf(_bytes);

  @override
  Map<String, Object?> toJson() => {'type': type, 'password': ?_password};

  @override
  List<Uint8List> get files => [_bytes];

  @override
  Unpacked readResult(Object? json, List<Uint8List> files) {
    final result = json! as Map<String, Object?>;
    final error = result['error'];
    if (error == _wrongPassword) throw const WrongPassword();
    if (error is String) {
      throw Unreadable(UnreadableReason.values.byName(error));
    }

    final reason = result['reason'] as String?;

    return Unpacked(
      readFiles(result['files'], files),
      SignatureCheck(
        SignatureState.values.byName(result['signature']! as String),
        reason == null ? null : UnverifiedReason.values.byName(reason),
      ),
    );
  }

  static Future<TaskMessage> perform(
    Map<String, Object?> json,
    Uint8List bytes,
    void Function()? onStart,
  ) async {
    final reader = canHavePdf(bytes)
        ? PdfiumReader(
            await loadPdfium(),
            maxOutput: maxUnpackedBytes,
            maxCharacters: maxCharacters,
          )
        : null;
    onStart?.call();

    Object result;
    final files = <Uint8List>[];

    try {
      final unpacked = await unpackStatement(
        bytes,
        reader,
        password: json['password'] as String?,
      );
      result = {
        'files': writeFiles(unpacked.files),
        'signature': unpacked.signature.state.name,
        'reason': unpacked.signature.reason?.name,
      };
      files.addAll(bytesOf(unpacked.files));
    } on WrongPassword {
      result = {'error': _wrongPassword};
    } on Unreadable catch (e) {
      result = {'error': e.reason.name};
    }

    return (json: jsonEncode(result), files: files);
  }

  static const _wrongPassword = 'wrongPassword';

  /// The [files] in JSON, without what [bytesOf] gives.
  static List<Object?> writeFiles(List<UnpackedFile> files) => [
    for (final file in files)
      {
        'name': file.name,
        if (file is PdfFile) 'pages': file.pages.map(_writePage).toList(),
      },
  ];

  static List<Uint8List> bytesOf(List<UnpackedFile> files) => [
    for (final file in files)
      if (file is PlainFile) file.bytes,
  ];

  /// What [writeFiles] and [bytesOf] have made.
  static List<UnpackedFile> readFiles(Object? json, List<Uint8List> bytes) {
    var next = 0;

    return [
      for (final file in json! as List<Object?>)
        if (file case {'pages': final List<Object?> pages})
          PdfFile(file['name'] as String?, pages.map(_readPage).toList())
        else if (file case {'name': final String? name})
          PlainFile(name, bytes[next++]),
    ];
  }

  static List<Object?> _writePage(PdfPage page) => [
    page.width,
    page.height,
    [
      for (final run in page.runs)
        [run.text, run.left, run.top, run.right, run.bottom],
    ],
  ];

  static PdfPage _readPage(Object? json) {
    final [width as num, height as num, runs as List<Object?>] =
        json! as List<Object?>;

    return PdfPage(
      width: width.toDouble(),
      height: height.toDouble(),
      runs: [
        for (final run in runs)
          if (run case [
            final String text,
            final num left,
            final num top,
            final num right,
            final num bottom,
          ])
            PdfTextRun(
              text,
              left.toDouble(),
              top.toDouble(),
              right.toDouble(),
              bottom.toDouble(),
            ),
      ],
    );
  }
}
