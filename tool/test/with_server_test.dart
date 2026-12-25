import 'dart:io';

import 'package:test/test.dart';

void main() {
  late Directory bin;

  // A stand-in for dart: nothing is built or started.
  setUp(() {
    bin = Directory.systemTemp.createTempSync('with_server');
    final dart = File('${bin.path}/dart')
      ..writeAsStringSync('#!/bin/sh\necho built >&2\nexit 3\n');
    Process.runSync('chmod', ['+x', dart.path]);
  });
  tearDown(() => bin.deleteSync(recursive: true));

  String run(String url) =>
      Process.runSync(
            'tool/with_server.sh',
            ['true'],
            environment: {
              'TEST_DATABASE_URL': url,
              'PATH': '${bin.path}:${Platform.environment['PATH']}',
            },
          ).stderr
          as String;

  for (final url in [
    'postgres://localhost/x_test',
    'postgres://user:word@localhost:5432/x_test?sslmode=disable',
  ]) {
    test('starts on $url', () => expect(run(url), 'built\n'));
  }

  for (final url in [
    'postgres://localhost/vektor',
    'postgres://localhost/x_test?database=vektor',
    'postgres://localhost/x_test?sslmode=disable&database=vektor',
    'postgres://localhost/x_test?d%61tabase=vektor',
    'postgres://localhost/vektor/x_test',
    'postgres://localhost/vektor?name=/x_test',
    'postgres://localhost/vektor#/x_test',
    'postgres://x_test',
  ]) {
    test(
      'does not start on $url',
      () => expect(run(url), contains('must name a database')),
    );
  }
}
