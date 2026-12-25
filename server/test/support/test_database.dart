import 'dart:io';

import 'package:vektor_server/src/store/db.dart';

/// TEST_DATABASE_URL. The tests drop everything in this database, so its name
/// must end with `_test`.
String testDatabaseUrl() {
  final url = Platform.environment['TEST_DATABASE_URL'];

  if (url == null || !isTestDatabase(url)) {
    throw StateError(
      'TEST_DATABASE_URL must name a database that ends with _test',
    );
  }

  return url;
}

/// Whether the name of the database in [url], as the driver takes it, ends with
/// `_test`: its `database` parameter would win over the path, and of a longer
/// path it takes only the first part.
bool isTestDatabase(String url) {
  final uri = Uri.parse(url);

  return !uri.queryParameters.containsKey('database') &&
      uri.pathSegments.length == 1 &&
      uri.pathSegments.single.endsWith('_test');
}

/// Leaves an empty `public` schema.
Future<void> resetDatabase(Db db) => db.transaction((tx) async {
  await tx.execute('DROP SCHEMA public CASCADE');
  await tx.execute('CREATE SCHEMA public');
});
