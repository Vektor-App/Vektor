import 'dart:math';

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import 'theme.dart';

/// Whatever inside the [child] scrolls into view, such as the caret when the
/// keyboard slides in, brings all of it; one that is too high is shown from its
/// top. For a message, and for what has to be seen together with it.
class SeenWhole extends SingleChildRenderObjectWidget {
  const SeenWhole({
    required Widget super.child,
    this.hasMessage = true,
    super.key,
  });

  /// Scrolls to the first message below [root], if there is one.
  static void showMessage(RenderObject root) => _show(root);

  static bool _show(RenderObject root) {
    if (root is _RenderSeenWhole && root.hasMessage) {
      root.showOnScreen();
      return true;
    }

    var isShown = false;
    root.visitChildren((child) => isShown = isShown || _show(child));

    return isShown;
  }

  /// False: nothing special.
  final bool hasMessage;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderSeenWhole(hasMessage);

  @override
  void updateRenderObject(
    BuildContext context,
    covariant RenderObject renderObject,
  ) => (renderObject as _RenderSeenWhole).hasMessage = hasMessage;
}

class _RenderSeenWhole extends RenderProxyBox {
  _RenderSeenWhole(this.hasMessage);

  bool hasMessage;

  @override
  void showOnScreen({
    RenderObject? descendant,
    Rect? rect,
    Duration duration = Duration.zero,
    Curve curve = Curves.ease,
  }) {
    final viewport = RenderAbstractViewport.maybeOf(this) as RenderBox?;

    // Without a part of it a screen reader asks for exactly this [descendant].
    final isAsked = descendant != null && rect == null;

    if (!hasMessage || isAsked || viewport == null) {
      return super.showOnScreen(
        descendant: descendant,
        rect: rect,
        duration: duration,
        curve: curve,
      );
    }

    super.showOnScreen(
      descendant: this,
      rect: Rect.fromLTWH(
        0,
        -AppSpace.inline,
        size.width,
        min(size.height + 2 * AppSpace.inline, viewport.size.height),
      ),
      duration: duration,
      curve: curve,
    );
  }
}
