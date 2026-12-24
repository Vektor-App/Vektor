import 'dart:async';

import 'package:shelf/shelf.dart';

import '../limits.dart';

/// The rest of the body is in [rest], paused.
class _BodyTooLarge implements Exception {
  const _BodyTooLarge(this.rest);

  final StreamSubscription<List<int>> rest;
}

/// Answers 413 when the body is over [maxBodyBytes], or over the limit of its
/// path in [byPath]. Counts the bytes as they arrive: a chunked request has no
/// length to trust.
Middleware bodyLimit({Map<String, int> byPath = const {}}) =>
    (handler) => (request) async {
      final limit = byPath[request.requestedUri.path] ?? maxBodyBytes;

      try {
        if ((request.contentLength ?? 0) > limit) {
          throw _BodyTooLarge(request.read().listen(null)..pause());
        }

        return await handler(
          request.change(body: _limited(request.read(), limit)),
        );
      } on _BodyTooLarge catch (e) {
        await _discard(e.rest);

        return Response(413);
      }
    };

/// Fails after [limit] bytes and leaves the rest of [body] to [_BodyTooLarge].
Stream<List<int>> _limited(Stream<List<int>> body, int limit) {
  final controller = StreamController<List<int>>();
  var received = 0;

  controller.onListen = () {
    late final StreamSubscription<List<int>> subscription;
    subscription = body.listen(
      (chunk) {
        received += chunk.length;

        if (received > limit) {
          subscription.pause();
          controller.addError(_BodyTooLarge(subscription));
        } else {
          controller.add(chunk);
        }
      },
      onError: controller.addError,
      onDone: controller.close,
    );

    controller
      ..onPause = subscription.pause
      ..onResume = subscription.resume
      ..onCancel = () => received > limit ? null : subscription.cancel();
  };

  return controller.stream;
}

/// Reads [rest] to its end, but no more than [maxDiscardedBytes] and no longer
/// than [discardTimeout]. dart:io closes a connection with unread bytes by a
/// reset, and the client loses the answer. For the same reason [rest] is never
/// cancelled: that closes the connection at once.
Future<void> _discard(StreamSubscription<List<int>> rest) {
  final done = Completer<void>();
  var discarded = 0;

  void stop() {
    rest.pause();
    if (!done.isCompleted) done.complete();
  }

  rest
    ..onData((chunk) {
      discarded += chunk.length;
      if (discarded > maxDiscardedBytes) stop();
    })
    ..onError((Object _) => stop())
    ..onDone(stop)
    ..resume();

  return done.future.timeout(discardTimeout, onTimeout: stop);
}
