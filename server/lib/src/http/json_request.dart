import 'dart:convert';

import 'package:shelf/shelf.dart';
import 'package:vektor_core/vektor_core.dart';

/// The body of [request]. Throws `invalidPayload` if it is not JSON.
Future<Object?> readJson(Request request) async {
  try {
    return jsonDecode(await request.readAsString());
  } on FormatException {
    // The text of the exception repeats the body.
    throw DomainError.invalidPayload('');
  }
}
