import 'dart:io';

import 'package:shelf/shelf.dart';
import 'package:shelf_static/shelf_static.dart';

/// Serves the files of the web build in [web], and its `index.html` for any
/// other path. A missing file of `/fonts/` is 404: Flutter would parse the page
/// as a font.
Handler webFiles(Directory web) {
  final files = createStaticHandler(web.path, defaultDocument: 'index.html');

  return Cascade()
      .add(files)
      .add(
        (request) => request.url.path.startsWith('fonts/')
            ? Response.notFound(null)
            : files(
                Request(
                  request.method,
                  request.requestedUri.resolve('/'),
                  headers: request.headers,
                ),
              ),
      )
      .handler;
}
