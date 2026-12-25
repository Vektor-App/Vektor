import 'dart:ffi';
import 'dart:typed_data';

import 'package:ffi/ffi.dart';
import 'package:pdfium_flutter/pdfium_flutter.dart' as native;

import 'pdfium.dart';

Future<Pdfium> loadPdfium() async {
  // Again in the next isolate: the second call does nothing.
  final library = native.getPdfium()..FPDF_InitLibrary();

  return _NativePdfium(library);
}

class _NativePdfium implements Pdfium {
  _NativePdfium(this._library);

  final native.PDFium _library;

  @override
  int allocate(int length) => malloc<Uint8>(length).address;

  @override
  void free(int address) => malloc.free(Pointer<Uint8>.fromAddress(address));

  @override
  Uint8List memory(int address, int length) =>
      Pointer<Uint8>.fromAddress(address).asTypedList(length);

  @override
  int loadDocument(int data, int length, int password) =>
      _library.FPDF_LoadMemDocument64(
        Pointer.fromAddress(data),
        length,
        Pointer.fromAddress(password),
      ).address;

  @override
  void closeDocument(int document) =>
      _library.FPDF_CloseDocument(Pointer.fromAddress(document));

  @override
  int lastError() => _library.FPDF_GetLastError();

  @override
  int pageCount(int document) =>
      _library.FPDF_GetPageCount(Pointer.fromAddress(document));

  @override
  int loadPage(int document, int index) =>
      _library.FPDF_LoadPage(Pointer.fromAddress(document), index).address;

  @override
  void closePage(int page) =>
      _library.FPDF_ClosePage(Pointer.fromAddress(page));

  @override
  (double, double) pageSize(int page) => (
    _library.FPDF_GetPageWidthF(Pointer.fromAddress(page)),
    _library.FPDF_GetPageHeightF(Pointer.fromAddress(page)),
  );

  @override
  (int, int) toDevice(int page, int width, int height, double x, double y) =>
      using((arena) {
        final out = arena<Int>(2);
        _library.FPDF_PageToDevice(
          Pointer.fromAddress(page),
          0,
          0,
          width,
          height,
          0,
          x,
          y,
          out,
          out + 1,
        );

        return (out[0], out[1]);
      });

  @override
  int loadText(int page) =>
      _library.FPDFText_LoadPage(Pointer.fromAddress(page)).address;

  @override
  void closeText(int text) =>
      _library.FPDFText_ClosePage(Pointer.fromAddress(text));

  @override
  int charCount(int text) =>
      _library.FPDFText_CountChars(Pointer.fromAddress(text));

  @override
  int charCode(int text, int index) =>
      _library.FPDFText_GetUnicode(Pointer.fromAddress(text), index);

  @override
  bool isGenerated(int text, int index) =>
      _library.FPDFText_IsGenerated(Pointer.fromAddress(text), index) == 1;

  @override
  (double, double, double, double)? charBox(int text, int index) =>
      using((arena) {
        final out = arena<Double>(4);
        // Left, right, bottom, top.
        final isFound = _library.FPDFText_GetCharBox(
          Pointer.fromAddress(text),
          index,
          out,
          out + 1,
          out + 2,
          out + 3,
        );

        return isFound == 0 ? null : (out[0], out[2], out[1], out[3]);
      });

  @override
  int attachmentCount(int document) =>
      _library.FPDFDoc_GetAttachmentCount(Pointer.fromAddress(document));

  @override
  int attachment(int document, int index) => _library.FPDFDoc_GetAttachment(
    Pointer.fromAddress(document),
    index,
  ).address;

  @override
  int attachmentName(int attachment, int buffer, int length) =>
      _library.FPDFAttachment_GetName(
        Pointer.fromAddress(attachment),
        Pointer.fromAddress(buffer),
        length,
      );

  @override
  int? attachmentFile(int attachment, int buffer, int length) => using((arena) {
    final out = arena<UnsignedLong>();
    final isRead = _library.FPDFAttachment_GetFile(
      Pointer.fromAddress(attachment),
      Pointer.fromAddress(buffer),
      length,
      out,
    );

    return isRead == 0 ? null : out.value;
  });
}
