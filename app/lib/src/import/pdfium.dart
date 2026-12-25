import 'dart:typed_data';

export 'pdfium_native.dart' if (dart.library.js_interop) 'pdfium_web.dart';

/// The functions of pdfium that the app needs, the same for the library of the
/// device and for the WebAssembly build. Handles and addresses are numbers, 0
/// is an error.
///
/// pdfium is not safe for threads: one isolate at a time (see `ParseTask`).
abstract interface class Pdfium {
  int allocate(int length);
  void free(int address);

  /// The memory itself, only until the next call of any function.
  Uint8List memory(int address, int length);

  int loadDocument(int data, int length, int password);
  void closeDocument(int document);

  /// Why [loadDocument] has failed: `FPDF_ERR_*`.
  int lastError();

  int pageCount(int document);
  int loadPage(int document, int index);
  void closePage(int page);
  (double width, double height) pageSize(int page);

  /// From the space of the page to a picture of it of [width] × [height].
  (int x, int y) toDevice(int page, int width, int height, double x, double y);

  int loadText(int page);
  void closeText(int text);
  int charCount(int text);
  int charCode(int text, int index);

  /// Whether pdfium has added the character: a space or the end of a line.
  bool isGenerated(int text, int index);

  /// In the space of the page. Null when the character has no box.
  (double left, double bottom, double right, double top)? charBox(
    int text,
    int index,
  );

  int attachmentCount(int document);
  int attachment(int document, int index);

  /// Writes the name in UTF-16 with a zero at the end when [length] is enough,
  /// and returns the length in bytes in any case.
  int attachmentName(int attachment, int buffer, int length);

  /// Like [attachmentName], for the content. Null when it cannot be read.
  int? attachmentFile(int attachment, int buffer, int length);
}
