import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

/// Compiles `bin/<name>.dart` into `build/<name>`.
Future<void> buildBinary(String name) async {
  Directory('build').createSync();
  final result = await Process.run(Platform.resolvedExecutable, [
    'compile',
    'exe',
    'bin/$name.dart',
    '-o',
    'build/$name',
  ]);

  if (result.exitCode != 0) {
    throw StateError('${result.stdout}${result.stderr}');
  }
}

/// The compiled server binary. It is the same file `tool/with_server.sh` runs.
class ServerProcess {
  ServerProcess._(this._process) {
    final lines = _process.stdout
        .transform(utf8.decoder)
        .transform(const LineSplitter());
    final errors = _process.stderr
        .transform(utf8.decoder)
        .transform(const LineSplitter());

    _done = Future.wait([lines.forEach(_add), errors.forEach(_add)])
        .then((_) => _changes.close());
  }

  static Future<void> build() => buildBinary('server');

  static Future<ServerProcess> start(
    String databaseUrl, {
    Map<String, String> environment = const {},
  }) async {
    final server = ServerProcess._(
      await Process.start(
        'build/server',
        [],
        environment: {
          'DATABASE_URL': databaseUrl,
          'VEKTOR_HTTP_PORT': '0',
          ...environment,
        },
      ),
    );
    addTearDown(() async {
      server._process.kill(ProcessSignal.sigkill);
      await server.exitCode;
    });

    return server;
  }

  final Process _process;
  final _output = <String>[];
  final _changes = StreamController<void>.broadcast();
  late final Future<void> _done;

  String get output => _output.join('\n');

  /// Completes after the whole output is read.
  Future<int> get exitCode async {
    await _done;

    return _process.exitCode;
  }

  Future<Uri> get url async {
    final match = await waitFor(RegExp(r'listening on port (\d+)'));

    return Uri.parse('http://127.0.0.1:${match[1]}');
  }

  void terminate() => _process.kill();

  /// The first match in the output, now or later.
  Future<RegExpMatch> waitFor(RegExp pattern) async {
    if (pattern.firstMatch(output) case final match?) return match;

    await for (final _ in _changes.stream) {
      if (pattern.firstMatch(output) case final match?) return match;
    }

    throw StateError(
      'The server exited without "${pattern.pattern}":\n$output',
    );
  }

  void _add(String line) {
    _output.add(line);
    _changes.add(null);
  }
}
