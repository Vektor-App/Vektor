import 'dart:io';

import 'package:shelf/shelf.dart';

const _ipKey = 'vektor.client_ip';

/// The address found by [clientAddress]. Null only outside of a real server.
String? clientIp(Request request) => request.context[_ipKey] as String?;

/// Finds the address of the client: the one the proxy names in
/// `X-Forwarded-For` if the request comes from [trustedProxy], otherwise the
/// other end of the connection.
Middleware clientAddress(InternetAddress? trustedProxy) =>
    (handler) => (request) {
      final connection =
          request.context['shelf.io.connection_info'] as HttpConnectionInfo?;
      final peer = connection?.remoteAddress;
      // The proxy adds its own value at the end, the rest is from the client.
      final forwarded = peer != null && peer == trustedProxy
          ? InternetAddress.tryParse(
              request.headers['x-forwarded-for']?.split(',').last.trim() ?? '',
            )
          : null;

      return handler(
        request.change(context: {_ipKey: (forwarded ?? peer)?.address}),
      );
    };
