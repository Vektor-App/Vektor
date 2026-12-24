import 'dart:async';

import 'package:shelf/shelf.dart';

import '../limits.dart';

class _BodyTooLarge implements Exception {
  const _BodyTooLarge();
}

/// Answers 413 when the body is over [maxBodyBytes], or over the limit of its
/// path in [byPath]. Counts the bytes as they arrive: a chunked request has no
/// length to trust.
Middleware bodyLimit({Map<String, int> byPath = const {}}) =>
    (handler) => (request) async {
      final limit = byPath[request.requestedUri.path] ?? maxBodyBytes;
      if ((request.contentLength ?? 0) > limit) return Response(413);

      try {
        return await handler(
          request.change(body: _limited(request.read(), limit)),
        );
      } on _BodyTooLarge {
        return Response(413);
      }
    };

/// Fails after [limit] bytes. Then [body] stays paused: cancelling it would
/// make dart:io close the connection before the answer is sent.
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
          controller.addError(const _BodyTooLarge());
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
