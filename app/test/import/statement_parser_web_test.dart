@TestOn('browser')
library;

import 'package:http/http.dart' as http;
import 'package:test/test.dart';
import 'package:vektor_app/src/parse/worker_parse_runner.dart';

import 'statement_contract.dart';

/// S-17j: the Web Worker, see `container_unpacker_web_test.dart`.
void main() => group(
  'S-17j',
  () => testStatements(
    () => WorkerParseRunner(Uri.parse('/parse/parse_worker.js')),
    (name) => http.readBytes(Uri.parse('/fixtures/statements/$name')),
  ),
);
