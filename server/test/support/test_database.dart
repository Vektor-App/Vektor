import 'dart:io';

import 'package:vektor_server/src/store/db.dart';

/// TEST_DATABASE_URL. The tests drop everything in this database, so its name
/// must end with `_test`.
String testDatabaseUrl() {
  final url = Platform.environment['TEST_DATABASE_URL'];

  if (url == null || !Uri.parse(url).path.endsWith('_test')) {
    throw StateError(
      'TEST_DATABASE_URL must name a database that ends with _test',
    );
  }

  return url;
}

/// Leaves an empty `public` schema.
Future<void> resetDatabase(Db db) => db.transaction((tx) async {
  await tx.execute('DROP SCHEMA public CASCADE');
  await tx.execute('CREATE SCHEMA public');
});
