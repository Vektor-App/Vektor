import 'dart:convert';

import 'package:shelf/shelf.dart';
import 'package:shelf_router/shelf_router.dart';
import 'package:vektor_core/vektor_core.dart';

import '../limits.dart';
import '../log.dart';
import 'request_log.dart';

class HttpApi {
  HttpApi({
    required this._checkDatabase,
    required this._clock,
    required this._log,
  });

  final Future<void> Function() _checkDatabase;
  final Clock _clock;
  final Log _log;
  ({DateTime at, Future<bool> isUp})? _lastCheck;

  late final Handler handler = const Pipeline()
      .addMiddleware(requestLog(_clock, _log))
      .addHandler((Router()..get('/health', _health)).call);

  Future<Response> _health(Request request) async {
    final isUp = await _isDatabaseUp();

    return Response(
      isUp ? 200 : 503,
      body: jsonEncode({'status': isUp ? 'up' : 'down'}),
      headers: {
        'content-type': 'application/json',
        'cache-control': 'no-store',
      },
    );
  }

  /// Keeps the future, so requests during a check share it.
  Future<bool> _isDatabaseUp() {
    final now = _clock.now();
    final last = _lastCheck;
    if (last != null && now.difference(last.at).abs() < healthCacheTtl) {
      return last.isUp;
    }

    final isUp = _runCheck();
    _lastCheck = (at: now, isUp: isUp);

    return isUp;
  }

  Future<bool> _runCheck() async {
    try {
      await _checkDatabase();

      return true;
    } catch (e) {
      _log.error('health check', e);

      return false;
    }
  }
}
