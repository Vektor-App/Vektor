import 'dart:io';

import 'package:vektor_core/vektor_core.dart';

import 'store/db_exception.dart';

class Log {
  Log(this._clock, this._out);

  final Clock _clock;
  final StringSink _out;

  void info(String message) => _write('info', message);

  /// Writes only the type and the code of [error]: its text can contain user
  /// data, SQL or the database URL.
  void error(String context, Object error) {
    final code = switch (error) {
      DbException(:final code) => ' $code',
      SocketException(:final osError?) => ' ${osError.errorCode}',
      _ => '',
    };

    _write('error', '$context: ${error.runtimeType}$code');
  }

  void _write(String level, String message) =>
      _out.writeln('${_clock.now().toIso8601String()} $level $message');
}
