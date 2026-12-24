import 'package:flutter/foundation.dart';

/// Why an address is not a [ServerUrl].
enum ServerUrlError implements Exception {
  notAnAddress,

  /// The token and all data would travel in plain text (T-I6).
  notHttps,

  /// It has a path, a query or a login: requests go to the origin only, so the
  /// password would go to another place than the user has asked for.
  notOnlyServer,
}

/// The origin of a server, in one spelling: it is a part of the name of the
/// local database.
extension type const ServerUrl._(Uri uri) {
  /// `https://` is added when there is no scheme. `http://localhost` is only for
  /// debug and profile builds, and for the web, where the browser has already
  /// loaded the app from there. Throws a [ServerUrlError].
  factory ServerUrl.parse(
    String text, {
    bool allowLocalhost = kIsWeb || !kReleaseMode,
  }) {
    final trimmed = text.trim();
    final uri = Uri.tryParse(
      trimmed.contains('://') ? trimmed : 'https://$trimmed',
    );
    // A host with other characters than ASCII letters is kept as %-codes, and
    // no name service knows such a name.
    if (uri == null ||
        uri.host.isEmpty ||
        uri.host.contains('%') ||
        uri.hasPort && (uri.port < 1 || uri.port > 65535)) {
      throw ServerUrlError.notAnAddress;
    }

    final isLocal = uri.isScheme('http') && uri.host == 'localhost';
    if (!uri.isScheme('https') && !(allowLocalhost && isLocal)) {
      throw ServerUrlError.notHttps;
    }

    final hasMore =
        uri.userInfo.isNotEmpty ||
        uri.hasQuery ||
        uri.hasFragment ||
        !(uri.path.isEmpty || uri.path == '/');
    if (hasMore) throw ServerUrlError.notOnlyServer;

    return ServerUrl._(Uri.parse(uri.origin));
  }
}
