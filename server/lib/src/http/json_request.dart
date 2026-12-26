import 'dart:convert';
import 'dart:typed_data';

import 'package:shelf/shelf.dart';
import 'package:vektor_core/vektor_core.dart';

/// The body of [request]. Throws `invalidPayload` if it is not JSON.
Future<Object?> readJson(Request request) async =>
    parseJson(request, await readBody(request));

Future<Uint8List> readBody(Request request) async {
  final body = BytesBuilder(copy: false);
  await request.read().forEach(body.add);

  return body.takeBytes();
}

/// The same for the [body] that was already read.
Object? parseJson(Request request, List<int> body) {
  try {
    return jsonDecode((request.encoding ?? utf8).decode(body));
  } on FormatException {
    // The text of the exception repeats the body.
    throw DomainError.invalidPayload('');
  }
}
