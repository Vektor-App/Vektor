import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'pdf_reader.dart';
import 'pdfium.dart';

/// Runs only in a `ParseRunner`: pdfium blocks, and the file can be hostile.
class PdfiumReader implements PdfReader {
  const PdfiumReader(this._pdfium, {required this.maxOutput});

  final Pdfium _pdfium;

  /// For the attachments and the text of one file together, in bytes.
  final int maxOutput;

  static const _maxAttachments = 100;

  /// 200 inches is the largest page of the format.
  static const _maxPageSize = 14400;

  /// The boxes come as whole numbers, so the page is a picture of this many
  /// pixels for one point.
  static const _scale = 100;

  @override
  Future<PdfDoc> open(Uint8List bytes, {String? password}) async {
    final data = _copy(bytes);
    try {
      final document = _open(data, bytes.length, password);
      try {
        final (attachments, left) = _attachments(document);

        return PdfDoc(attachments: attachments, pages: _pages(document, left));
      } finally {
        _pdfium.closeDocument(document);
      }
    } finally {
      _pdfium.free(data);
    }
  }

  int _open(int data, int length, String? password) {
    // With a zero at the end, as C wants it.
    final text = password == null
        ? null
        : Uint8List.fromList([...utf8.encode(password), 0]);
    final address = text == null ? 0 : _copy(text);
    final document = _pdfium.loadDocument(data, length, address);
    final error = document == 0 ? _pdfium.lastError() : 0;

    if (text != null) {
      _pdfium.memory(address, text.length).fillRange(0, text.length, 0);
      _pdfium.free(address);
    }
    if (document != 0) return document;

    throw switch (error) {
      4 => const WrongPassword(),
      5 => const Unreadable(UnreadableReason.unsupported),
      _ => const Unreadable(UnreadableReason.damaged),
    };
  }

  /// Also how much of [maxOutput] is left.
  (List<PdfAttachment>, int) _attachments(int document) {
    final count = _pdfium.attachmentCount(document);
    if (count > _maxAttachments) {
      throw const Unreadable(UnreadableReason.tooLarge);
    }

    var left = maxOutput;
    final attachments = <PdfAttachment>[];

    for (var i = 0; i < count; i++) {
      final handle = _pdfium.attachment(document, i);
      if (handle == 0) continue;

      final size = _pdfium.attachmentFile(handle, 0, 0);
      // One that is only named does not make the statement unreadable.
      if (size == null || size == 0) continue;
      if (size > left) throw const Unreadable(UnreadableReason.tooLarge);

      left -= size;
      final bytes = _read(
        size,
        (buffer) => _pdfium.attachmentFile(handle, buffer, size),
      );
      attachments.add(PdfAttachment(_name(handle), bytes));
    }

    return (attachments, left);
  }

  String _name(int attachment) {
    final length = _pdfium.attachmentName(attachment, 0, 0);
    if (length <= 2 || length > 2048) return '';

    final bytes = _read(
      length,
      (buffer) => _pdfium.attachmentName(attachment, buffer, length),
    );

    return String.fromCharCodes([
      for (var i = 0; i + 3 < length; i += 2) bytes[i] | bytes[i + 1] << 8,
    ]);
  }

  List<PdfPage> _pages(int document, int maxText) {
    var left = maxText;
    final pages = <PdfPage>[];

    for (var i = 0; i < _pdfium.pageCount(document); i++) {
      final page = _pdfium.loadPage(document, i);
      if (page == 0) throw const Unreadable(UnreadableReason.damaged);

      try {
        final text = _pdfium.loadText(page);
        if (text == 0) throw const Unreadable(UnreadableReason.damaged);

        try {
          // Two bytes for a character.
          left -= _pdfium.charCount(text) * 2;
          if (left < 0) throw const Unreadable(UnreadableReason.tooLarge);

          pages.add(_page(page, text));
        } finally {
          _pdfium.closeText(text);
        }
      } finally {
        _pdfium.closePage(page);
      }
    }

    return pages;
  }

  PdfPage _page(int page, int text) {
    final (width, height) = _pdfium.pageSize(page);
    if (!(width <= _maxPageSize && height <= _maxPageSize)) {
      throw const Unreadable(UnreadableReason.damaged);
    }

    final runs = <PdfTextRun>[];
    final codes = <int>[];
    var box = (double.infinity, double.infinity, 0.0, 0.0);

    void endRun() {
      final run = String.fromCharCodes(codes).trim();
      if (run.isNotEmpty) {
        runs.add(PdfTextRun(run, box.$1, box.$2, box.$3, box.$4));
      }

      codes.clear();
      box = (double.infinity, double.infinity, 0.0, 0.0);
    }

    for (var i = 0; i < _pdfium.charCount(text); i++) {
      final code = _pdfium.charCode(text, i);
      if (_pdfium.isGenerated(text, i) || code == 10 || code == 13) {
        endRun();
        continue;
      }
      // Not a character.
      if (code == 0 || code > 0x10FFFF) continue;

      codes.add(code);
      final char = _pdfium.charBox(text, i);
      if (char == null) continue;

      final (x1, y1) = _shown(page, width, height, char.$1, char.$2);
      final (x2, y2) = _shown(page, width, height, char.$3, char.$4);
      box = (
        [box.$1, x1, x2].reduce(min),
        [box.$2, y1, y2].reduce(min),
        [box.$3, x1, x2].reduce(max),
        [box.$4, y1, y2].reduce(max),
      );
    }
    endRun();

    return PdfPage(width: width, height: height, runs: runs);
  }

  (double, double) _shown(
    int page,
    double width,
    double height,
    double x,
    double y,
  ) {
    final (shownX, shownY) = _pdfium.toDevice(
      page,
      (width * _scale).round(),
      (height * _scale).round(),
      x,
      y,
    );

    return (shownX / _scale, shownY / _scale);
  }

  int _copy(Uint8List bytes) {
    final address = _pdfium.allocate(bytes.length);
    if (address == 0) throw const Unreadable(UnreadableReason.tooLarge);

    _pdfium.memory(address, bytes.length).setAll(0, bytes);

    return address;
  }

  Uint8List _read(int length, void Function(int buffer) write) {
    final address = _pdfium.allocate(length);
    if (address == 0) throw const Unreadable(UnreadableReason.tooLarge);

    write(address);
    final bytes = Uint8List.fromList(_pdfium.memory(address, length));
    _pdfium.free(address);

    return bytes;
  }
}
