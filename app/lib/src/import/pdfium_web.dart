// The names of the functions in `pdfium.js`.
// ignore_for_file: non_constant_identifier_names

import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';

import 'pdfium.dart';

/// Only in a Web Worker: `pdfium.js` and `pdfium.wasm` are next to its script.
Future<Pdfium> loadPdfium() async {
  // Not by `pdfium.js`: it says nothing when there is no connection.
  final response = await _fetch('pdfium.wasm').toDart;
  final isLoaded = Completer<void>();
  _module = _Module(
    wasmBinary: await response.arrayBuffer().toDart,
    onRuntimeInitialized: (() => isLoaded.complete()).toJS,
    onAbort: ((JSAny? _) {
      if (!isLoaded.isCompleted) isLoaded.completeError(StateError('pdfium'));
    }).toJS,
    // Not to the console: a message can have a part of the file.
    print: ((JSAny? _) {}).toJS,
    printErr: ((JSAny? _) {}).toJS,
  );
  _importScripts('pdfium.js');
  await isLoaded.future;
  _module._FPDF_InitLibrary();

  return _WebPdfium(_module);
}

class _WebPdfium implements Pdfium {
  _WebPdfium(this._library) : _out = _library._malloc(32);

  final _Module _library;

  /// For the values that come back through an address.
  final int _out;

  @override
  int allocate(int length) => _library._malloc(length);

  @override
  void free(int address) => _library._free(address);

  @override
  Uint8List memory(int address, int length) =>
      Uint8List.sublistView(_library.HEAPU8.toDart, address, address + length);

  @override
  int loadDocument(int data, int length, int password) =>
      _library._FPDF_LoadMemDocument64(data, length, password);

  @override
  void closeDocument(int document) => _library._FPDF_CloseDocument(document);

  @override
  int lastError() => _library._FPDF_GetLastError();

  @override
  int pageCount(int document) => _library._FPDF_GetPageCount(document);

  @override
  int loadPage(int document, int index) =>
      _library._FPDF_LoadPage(document, index);

  @override
  void closePage(int page) => _library._FPDF_ClosePage(page);

  @override
  (double, double) pageSize(int page) =>
      (_library._FPDF_GetPageWidthF(page), _library._FPDF_GetPageHeightF(page));

  @override
  (int, int) toDevice(int page, int width, int height, double x, double y) {
    _library._FPDF_PageToDevice(
      page,
      0,
      0,
      width,
      height,
      0,
      x,
      y,
      _out,
      _out + 4,
    );
    final out = ByteData.sublistView(memory(_out, 8));

    return (out.getInt32(0, Endian.little), out.getInt32(4, Endian.little));
  }

  @override
  int loadText(int page) => _library._FPDFText_LoadPage(page);

  @override
  void closeText(int text) => _library._FPDFText_ClosePage(text);

  @override
  int charCount(int text) => _library._FPDFText_CountChars(text);

  /// JavaScript sees the unsigned number as a signed one.
  @override
  int charCode(int text, int index) =>
      _library._FPDFText_GetUnicode(text, index).toUnsigned(32);

  @override
  bool isGenerated(int text, int index) =>
      _library._FPDFText_IsGenerated(text, index) == 1;

  @override
  (double, double, double, double)? charBox(int text, int index) {
    // Left, right, bottom, top.
    final isFound = _library._FPDFText_GetCharBox(
      text,
      index,
      _out,
      _out + 8,
      _out + 16,
      _out + 24,
    );
    if (isFound == 0) return null;

    final out = ByteData.sublistView(memory(_out, 32));
    double at(int offset) => out.getFloat64(offset, Endian.little);

    return (at(0), at(16), at(8), at(24));
  }

  @override
  int attachmentCount(int document) =>
      _library._FPDFDoc_GetAttachmentCount(document);

  @override
  int attachment(int document, int index) =>
      _library._FPDFDoc_GetAttachment(document, index);

  @override
  int attachmentName(int attachment, int buffer, int length) =>
      _library._FPDFAttachment_GetName(attachment, buffer, length);

  @override
  int? attachmentFile(int attachment, int buffer, int length) {
    if (_library._FPDFAttachment_GetFile(attachment, buffer, length, _out) ==
        0) {
      return null;
    }

    return ByteData.sublistView(memory(_out, 4)).getUint32(0, Endian.little);
  }
}

@JS('importScripts')
external void _importScripts(String url);

@JS('fetch')
external JSPromise<_Response> _fetch(String url);

extension type _Response._(JSObject _) implements JSObject {
  external JSPromise<JSArrayBuffer> arrayBuffer();
}

@JS('Module')
external _Module get _module;

@JS('Module')
external set _module(_Module module);

/// The module of Emscripten: `pdfium.js` takes the settings from it and adds
/// the functions.
extension type _Module._(JSObject _) implements JSObject {
  external factory _Module({
    JSArrayBuffer wasmBinary,
    JSFunction onRuntimeInitialized,
    JSFunction onAbort,
    JSFunction print,
    JSFunction printErr,
  });

  external JSUint8Array get HEAPU8;
  external int _malloc(int length);
  external void _free(int address);
  external void _FPDF_InitLibrary();
  external int _FPDF_LoadMemDocument64(int data, int length, int password);
  external void _FPDF_CloseDocument(int document);
  external int _FPDF_GetLastError();
  external int _FPDF_GetPageCount(int document);
  external int _FPDF_LoadPage(int document, int index);
  external void _FPDF_ClosePage(int page);
  external double _FPDF_GetPageWidthF(int page);
  external double _FPDF_GetPageHeightF(int page);
  external int _FPDF_PageToDevice(
    int page,
    int left,
    int top,
    int width,
    int height,
    int rotate,
    double x,
    double y,
    int outX,
    int outY,
  );
  external int _FPDFText_LoadPage(int page);
  external void _FPDFText_ClosePage(int text);
  external int _FPDFText_CountChars(int text);
  external int _FPDFText_GetUnicode(int text, int index);
  external int _FPDFText_IsGenerated(int text, int index);
  external int _FPDFText_GetCharBox(
    int text,
    int index,
    int left,
    int right,
    int bottom,
    int top,
  );
  external int _FPDFDoc_GetAttachmentCount(int document);
  external int _FPDFDoc_GetAttachment(int document, int index);
  external int _FPDFAttachment_GetName(int attachment, int buffer, int length);
  external int _FPDFAttachment_GetFile(
    int attachment,
    int buffer,
    int length,
    int outLength,
  );
}
