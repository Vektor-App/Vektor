import 'dart:io';

import 'server_process.dart';

typedef AdminResult = ({int exitCode, String out, String err});

/// The compiled `vektor-admin`.
abstract final class AdminProcess {
  static Future<void> build() => buildBinary('admin');

  static Future<AdminResult> run(String databaseUrl, List<String> args) async {
    final result = await Process.run(
      'build/admin',
      args,
      environment: {'DATABASE_URL': databaseUrl},
    );

    return (
      exitCode: result.exitCode,
      out: result.stdout as String,
      err: result.stderr as String,
    );
  }
}
