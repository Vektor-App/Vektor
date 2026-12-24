import 'package:shelf/shelf.dart';

/// Headers of every response, `docs/deploy.md` §3.
const securityHeaders = {
  'content-security-policy':
      "default-src 'none'; script-src 'self' 'wasm-unsafe-eval'; "
      "worker-src 'self' blob:; style-src 'self' 'unsafe-inline'; "
      "img-src 'self' data: blob:; font-src 'self'; connect-src 'self'; "
      "manifest-src 'self'; base-uri 'none'; form-action 'none'; "
      "frame-ancestors 'none'",
  'cross-origin-opener-policy': 'same-origin',
  'cross-origin-embedder-policy': 'require-corp',
  'cross-origin-resource-policy': 'same-origin',
  'strict-transport-security': 'max-age=31536000',
  'x-content-type-options': 'nosniff',
  'referrer-policy': 'no-referrer',
};

/// Adds [securityHeaders], and `Cache-Control` where the handler sets none.
Handler addSecurityHeaders(Handler handler) => (request) async {
  final response = await handler(request);
  final isApi = request.url.path.startsWith('v1/');

  return response.change(
    headers: {
      ...securityHeaders,
      if (!response.headers.containsKey('cache-control'))
        'cache-control': isApi ? 'no-store' : 'no-cache',
    },
  );
};
