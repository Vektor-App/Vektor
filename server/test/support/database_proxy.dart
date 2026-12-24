import 'dart:async';
import 'dart:io';

enum ProxyMode {
  /// Every connection is closed at once: the database is down.
  drop,

  /// Connections are accepted and never answered.
  hang,
  forward,
}

/// Stands between the server and the test database, so a test can take the
/// database down without stopping PostgreSQL.
class DatabaseProxy {
  DatabaseProxy._(this._listener, this._target, this._mode) {
    _listener.listen(_accept);
  }

  static Future<DatabaseProxy> start(String databaseUrl, ProxyMode mode) async {
    final listener = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);

    return DatabaseProxy._(listener, Uri.parse(databaseUrl), mode);
  }

  final ServerSocket _listener;
  final Uri _target;
  final _sockets = <Socket>{};
  final _accepted = StreamController<void>.broadcast();
  ProxyMode _mode;

  /// The next connection of the server.
  Future<void> get nextConnection => _accepted.stream.first;

  String get url =>
      _target.replace(host: '127.0.0.1', port: _listener.port).toString();

  /// A database that comes back does not revive connections that hang.
  set mode(ProxyMode mode) {
    _mode = mode;
    if (mode != ProxyMode.forward) _destroySockets();
  }

  Future<void> close() async {
    await _listener.close();
    _destroySockets();
  }

  Future<void> _accept(Socket client) async {
    if (_mode == ProxyMode.drop) return client.destroy();

    _sockets.add(client);
    _accepted.add(null);
    if (_mode == ProxyMode.hang) return;

    final database = await Socket.connect(_target.host, _target.port);
    _sockets.add(database);
    unawaited(_pipe(client, database));
    unawaited(_pipe(database, client));
  }

  Future<void> _pipe(Socket from, Socket to) async {
    try {
      await to.addStream(from);
    } on SocketException {
      // The other side is gone, which is what the test asked for.
    } finally {
      from.destroy();
      to.destroy();
    }
  }

  void _destroySockets() {
    for (final socket in _sockets) {
      socket.destroy();
    }

    _sockets.clear();
  }
}
