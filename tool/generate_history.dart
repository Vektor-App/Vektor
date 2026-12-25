import 'dart:io';

import '../server/test/support/history.dart';
import '../server/test/support/test_database.dart';

/// Fills the database of DATABASE_URL, where a server has made the tables, with
/// a made-up user with a history of 5 years, and says how long the feed takes.
/// The numbers and the names are made up; the database is one to throw away.
///
/// `DATABASE_URL="$TEST_DATABASE_URL" tool/with_server.sh \
///   dart run tool/generate_history.dart`
Future<void> main() async {
  final url = Platform.environment['DATABASE_URL'] ?? '';

  if (!isTestDatabase(url)) {
    stderr.writeln('The database in DATABASE_URL must end with _test');
    exitCode = 1;
    return;
  }

  final made = await makeHistory(url, onProgress: stdout.writeln);
  stdout.writeln(
    'login ${made.login}, temporary password ${made.temporaryPassword}\n'
    '${made.transactions} transactions: '
    'the rows ${made.load} ms, the feed with them ${made.feed} ms, '
    'one more expense ${made.entry} ms',
  );
}
