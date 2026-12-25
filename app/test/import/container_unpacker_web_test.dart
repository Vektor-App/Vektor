@TestOn('browser')
library;

import 'package:http/http.dart' as http;
import 'package:test/test.dart';
import 'package:vektor_app/src/parse/worker_parse_runner.dart';

import 'unpacker_contract.dart';

/// `tool/build_parse_worker.sh app/test/parse/parse_worker.js` makes the worker
/// and puts pdfium next to it.
void main() => testUnpacker(
  () => WorkerParseRunner(Uri.parse('/parse/parse_worker.js')),
  (name) => http.readBytes(Uri.parse('/fixtures/statements/$name')),
);
