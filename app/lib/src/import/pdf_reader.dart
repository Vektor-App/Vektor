import 'dart:typed_data';

/// What is in a PDF file. The boundary to pdfium.
abstract interface class PdfReader {
  /// Throws [WrongPassword], also when a password is needed and there is none,
  /// and [Unreadable].
  Future<PdfDoc> open(Uint8List bytes, {String? password});
}

class PdfDoc {
  const PdfDoc({required this.pages, this.attachments = const []});

  final List<PdfPage> pages;
  final List<PdfAttachment> attachments;
}

class PdfPage {
  const PdfPage({
    required this.width,
    required this.height,
    required this.runs,
  });

  final double width;
  final double height;
  final List<PdfTextRun> runs;
}

/// Characters that stand next to each other in one line. The box is in points
/// from the top left corner of the page as it is shown.
class PdfTextRun {
  const PdfTextRun(this.text, this.left, this.top, this.right, this.bottom);

  final String text;
  final double left;
  final double top;
  final double right;
  final double bottom;
}

class PdfAttachment {
  const PdfAttachment(this.name, this.bytes);

  final String name;
  final Uint8List bytes;
}

class WrongPassword implements Exception {
  const WrongPassword();

  @override
  String toString() => 'WrongPassword';
}

enum UnreadableReason {
  /// The file, or what comes out of it, is over the limit.
  tooLarge,
  timeout,
  damaged,

  /// Not because of the file: the reader did not load, or has crashed.
  failed,

  /// Protected in a way that pdfium does not know.
  unsupported,

  /// A signature without the signed file.
  noContent,

  /// The template is for another type of file or another encoding.
  wrongTemplate,
}

/// Nothing from the file is in it: no text, no name, no password.
class Unreadable implements Exception {
  const Unreadable(this.reason);

  final UnreadableReason reason;

  @override
  String toString() => 'Unreadable(${reason.name})';
}
