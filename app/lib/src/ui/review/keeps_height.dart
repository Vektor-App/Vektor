import 'dart:math';

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// While it [keeps], the [child] is at least as high as the one before it was,
/// so nothing below moves up under a finger.
class KeepsHeight extends SingleChildRenderObjectWidget {
  const KeepsHeight({
    required this.keeps,
    required Widget super.child,
    super.key,
  });

  final bool keeps;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderKeepsHeight(keeps);

  @override
  void updateRenderObject(
    BuildContext context,
    covariant RenderObject renderObject,
  ) => (renderObject as _RenderKeepsHeight).keeps = keeps;
}

class _RenderKeepsHeight extends RenderProxyBox {
  _RenderKeepsHeight(this._keeps);

  bool _keeps;
  var _last = Size.zero;

  set keeps(bool keeps) {
    if (keeps == _keeps) return;

    _keeps = keeps;
    markNeedsLayout();
  }

  @override
  void performLayout() {
    final isSame = _keeps && _last.width == constraints.maxWidth;

    child!.layout(
      isSame
          ? constraints.copyWith(
              minHeight: max(constraints.minHeight, _last.height),
            )
          : constraints,
      parentUsesSize: true,
    );
    size = _last = child!.size;
  }
}
