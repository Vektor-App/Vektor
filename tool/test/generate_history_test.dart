import 'dart:io';

import 'package:test/test.dart';

void main() {
  // Nothing listens there: it has to refuse before it connects.
  for (final url in [
    '',
    'postgres://user:word@localhost:1/vektor',
    'postgres://user:word@localhost:1/vektor?application_name=x_test',
    'postgres://user:word@vektor_test:1/vektor',
    'postgres://user:word@localhost:1/vektor/x_test',
    'postgres://user:word@localhost:1/x_test?database=vektor',
  ]) {
    test('NFR load: no made-up history for the database "$url"', () async {
      final result = await Process.run(
        'dart',
        ['run', 'tool/generate_history.dart'],
        environment: {'DATABASE_URL': url},
      );

      expect(result.exitCode, 1);
      expect(
        result.stderr,
        'The database in DATABASE_URL must end with _test\n',
      );
    }, timeout: const Timeout(Duration(minutes: 2)));
  }
}
