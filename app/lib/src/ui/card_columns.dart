import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import 'theme.dart';

const _gap = AppSpace.betweenCards;
const _maxColumns = 4;

/// How many columns the content of this [width] has, with its edges and without
/// the side bar.
int columnsFor(double width, double textScale, int cards) {
  final room = width >= 1600 * textScale
      ? _maxColumns
      : width >= 1200 * textScale
      ? 3
      : width >= 800 * textScale
      ? 2
      : 1;

  return min(room, max(1, cards));
}

/// Of the system, for the letters of a text: Android makes large ones grow less.
double textScaleOf(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(16) / 16;

/// The index of the first card of each column: the tallest column is as short as
/// possible, and the first ones are filled first. There are at least as many
/// [heights] as [columns].
@visibleForTesting
List<int> cutColumns(
  List<double> heights,
  int columns, [
  double spacing = _gap,
]) {
  var limit = heights.reduce(max);

  while (true) {
    final starts = [0];
    var height = heights.first;
    var next = double.infinity;

    for (var index = 1; index < heights.length; index++) {
      final together = height + spacing + heights[index];
      final isLastChance = heights.length - index == columns - starts.length;

      if (together <= limit && !isLastChance) {
        height = together;
        continue;
      }

      if (together > limit) next = min(next, together);

      starts.add(index);
      height = heights[index];
    }

    if (starts.length <= columns) return starts;

    limit = next;
  }
}

/// A long list is not measured as a whole: it is a lazy list of these blocks,
/// each one [CardColumns]. A block ends with the item with which it has 100 lines
/// or more, each item is one line by default.
List<List<T>> blocksOf<T>(Iterable<T> items, [int Function(T item)? linesOf]) {
  const enough = 100;
  final blocks = <List<T>>[];
  var lines = enough;

  for (final item in items) {
    if (lines >= enough) {
      blocks.add([]);
      lines = 0;
    }

    blocks.last.add(item);
    lines += linesOf?.call(item) ?? 1;
  }

  return blocks;
}

/// The cards of a screen in the order of a phone, in 1 to 4 columns that take
/// the whole width. A child without a height is not a card. What belongs together
/// is one child, see [CardGroup].
///
/// Cards do not jump: they are divided anew only with another number of columns,
/// another size of the letters or other children, and not for a new child while
/// the user types.
class CardColumns extends StatelessWidget {
  const CardColumns({
    required this.children,
    this.end,
    this.spacing = _gap,
    this.isInCard = false,
    super.key,
  });

  final List<Widget> children;

  /// Under the last card, as wide as a button at most. It is not a card: the
  /// columns are divided without it.
  final Widget? end;

  /// Under a child of a column.
  final double spacing;

  /// The children are lines of one card over the whole width. The columns are
  /// counted as without it, and their texts are as far apart as those of cards.
  final bool isInCard;

  @override
  Widget build(BuildContext context) => FocusTraversalGroup(
    policy: WidgetOrderTraversalPolicy(),
    child: Semantics(
      container: true,
      explicitChildNodes: true,
      child: _Columns(
        textScale: textScaleOf(context),
        hasEnd: end != null,
        spacing: spacing,
        isInCard: isInCard,
        children: [
          for (final (index, (key, child)) in [
            ...keyed(children),
            if (end case final end?) (const ValueKey('end'), end),
          ].indexed)
            FocusTraversalGroup(
              key: key,
              child: Semantics(
                container: true,
                explicitChildNodes: true,
                sortKey: OrdinalSortKey(index.toDouble()),
                child: child,
              ),
            ),
        ],
      ),
    ),
  );
}

/// One under another in one column: a card with its warning, a title with its
/// list, and the lines of a card.
class CardGroup extends StatelessWidget {
  const CardGroup({required this.children, super.key});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: _gap,
    children: [for (final child in children) AtMost.of(child)],
  );
}

/// The fields of a card: in their order, side by side where each gets its whole
/// [AtMost.field], multiplied by the size of the letters. A [Text] has a line of
/// its own.
class CardFields extends StatelessWidget {
  const CardFields({required this.children, super.key});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    const gap = AppSpace.cardPadding;
    final least = AtMost.field * textScaleOf(context);

    return LayoutBuilder(
      builder: (context, constraints) {
        double widthOf(int inRow) =>
            (constraints.maxWidth - (inRow - 1) * gap) / inRow;
        var inRow = 1;
        while (widthOf(inRow + 1) >= least) {
          inRow++;
        }
        // With large letters a place is wider than its field, or more of them
        // would come into the row.
        final place = min(widthOf(inRow), max(least, AtMost.field));

        return Wrap(
          spacing: gap,
          runSpacing: AppSpace.betweenFields,
          children: [
            for (final (key, child) in keyed(children))
              SizedBox(
                key: key,
                width: child is Text ? double.infinity : place,
                child: child is Text
                    ? AtMost.of(child)
                    : AtMost(width: AtMost.field, child: child),
              ),
          ],
        );
      },
    );
  }
}

/// A wrapped child keeps its state like in a [Column], when one before it comes
/// or goes.
Iterable<(Key, Widget)> keyed(List<Widget> children) sync* {
  final counts = <(Type, Key?), int>{};

  for (final child in children) {
    final kind = (child.runtimeType, child.key);
    final count = counts.update(kind, (count) => count + 1, ifAbsent: () => 0);

    yield (ValueKey((kind, count)), child);
  }
}

/// Keeps the [child] from being wider than [width], at the left of a wider place.
class AtMost extends SingleChildRenderObjectWidget {
  const AtMost({required this.width, required Widget super.child, super.key});

  /// What the [child] may have as a line of text or as a button. Any other one
  /// keeps its width.
  static Widget of(Widget child) => switch (child) {
    Text() => AtMost(width: line, key: child.key, child: child),
    ButtonStyleButton() => AtMost(width: field, key: child.key, child: child),
    _ => child,
  };

  /// A field or a button.
  static const field = 480.0;

  /// A line of text.
  static const line = 720.0;

  final double width;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderAtMost(width);

  @override
  void updateRenderObject(
    BuildContext context,
    covariant RenderObject renderObject,
  ) => (renderObject as _RenderAtMost).width = width;
}

class _RenderAtMost extends RenderShiftedBox {
  _RenderAtMost(this._width) : super(null);

  double _width;

  set width(double value) {
    if (value == _width) return;

    _width = value;
    markNeedsLayout();
  }

  BoxConstraints _inside(BoxConstraints constraints) => constraints.copyWith(
    minWidth: min(constraints.minWidth, _width),
    maxWidth: min(constraints.maxWidth, _width),
  );

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) =>
      constraints.constrain(child!.getDryLayout(_inside(constraints)));

  @override
  void performLayout() {
    child!.layout(_inside(constraints), parentUsesSize: true);
    size = constraints.constrain(child!.size);
  }
}

class _Columns extends MultiChildRenderObjectWidget {
  const _Columns({
    required this.textScale,
    required this.hasEnd,
    required this.spacing,
    required this.isInCard,
    required super.children,
  });

  final double textScale;

  /// The last one of the [children] is [CardColumns.end].
  final bool hasEnd;
  final double spacing;
  final bool isInCard;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderColumns(
    textScale,
    hasEnd: hasEnd,
    spacing: spacing,
    isInCard: isInCard,
  );

  @override
  void updateRenderObject(
    BuildContext context,
    covariant RenderObject renderObject,
  ) => (renderObject as _RenderColumns)
    ..textScale = textScale
    ..hasEnd = hasEnd
    ..spacing = spacing
    ..isInCard = isInCard;
}

class _ColumnData extends ContainerBoxParentData<RenderBox> {
  var column = 0;
}

class _RenderColumns extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _ColumnData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _ColumnData> {
  _RenderColumns(
    this._textScale, {
    required this._hasEnd,
    required this._spacing,
    required this._isInCard,
  });

  double _textScale;

  set textScale(double value) {
    if (value == _textScale) return;

    _textScale = value;
    markNeedsLayout();
  }

  bool _hasEnd;

  set hasEnd(bool value) {
    if (value == _hasEnd) return;

    _hasEnd = value;
    markNeedsLayout();
  }

  double _spacing;

  set spacing(double value) {
    if (value == _spacing) return;

    _spacing = value;
    markNeedsLayout();
  }

  bool _isInCard;

  set isInCard(bool value) {
    if (value == _isInCard) return;

    _isInCard = value;
    markNeedsLayout();
  }

  /// Between two columns: in a card as much as at its two sides.
  double get _between => _isInCard ? 2 * AppSpace.cardPadding : _gap;

  /// What the cards were divided for.
  ({int room, double textScale})? _cutFor;
  var _cards = <RenderBox>[];
  var _columns = 1;

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _ColumnData) child.parentData = _ColumnData();
  }

  _ColumnData _dataOf(RenderBox child) => child.parentData! as _ColumnData;

  double _widthIn(int columns) =>
      (constraints.maxWidth - (columns - 1) * _between) / columns;

  /// Gives those that have a height.
  List<RenderBox> _layoutIn(int columns) {
    final inside = BoxConstraints.tightFor(width: _widthIn(columns));
    final children = getChildrenAsList();
    if (_hasEnd) children.removeLast();
    for (final child in children) {
      child.layout(inside, parentUsesSize: true);
    }

    return [
      for (final child in children)
        if (child.size.height > 0) child,
    ];
  }

  @override
  void performLayout() {
    final edge = AppSpace.screenEdge + (_isInCard ? AppSpace.cardPadding : 0);
    final width = constraints.maxWidth + 2 * edge;
    final cutFor = (
      room: columnsFor(width, _textScale, _maxColumns),
      textScale: _textScale,
    );
    final isSameRoom = cutFor == _cutFor;
    if (!isSameRoom) {
      _columns = columnsFor(
        width,
        _textScale,
        _hasEnd ? childCount - 1 : childCount,
      );
    }

    var cards = _layoutIn(_columns);

    if (!isSameRoom || !listEquals(cards, _cards)) {
      if (isSameRoom && _isTypedIn(this)) {
        _addToColumns(cards);
      } else {
        final columns = columnsFor(width, _textScale, cards.length);
        if (columns != _columns) cards = _layoutIn(_columns = columns);

        _cut(cards);
      }

      _cutFor = cutFor;
      _cards = cards;
    }

    final bottoms = List.filled(_columns, 0.0);

    for (final card in cards) {
      final data = _dataOf(card);
      final bottom = bottoms[data.column];
      final top = bottom == 0 ? 0.0 : bottom + _spacing;

      data.offset = Offset(data.column * (_widthIn(_columns) + _between), top);
      bottoms[data.column] = top + card.size.height;
    }

    if (_hasEnd) _layoutEnd(lastChild!, cards.lastOrNull, bottoms);

    size = constraints.constrain(
      Size(constraints.maxWidth, bottoms.reduce(max)),
    );
  }

  void _layoutEnd(RenderBox end, RenderBox? last, List<double> bottoms) {
    end.layout(
      BoxConstraints.tightFor(width: min(_widthIn(_columns), AtMost.field)),
      parentUsesSize: true,
    );
    final column = last == null ? 0 : _dataOf(last).column;
    final top = last == null ? 0.0 : bottoms[column] + 2 * _gap;

    _dataOf(end).offset = Offset(column * (_widthIn(_columns) + _between), top);
    bottoms[column] = top + end.size.height;
  }

  void _cut(List<RenderBox> cards) {
    if (cards.isEmpty) return;

    final starts = cutColumns(
      [for (final card in cards) card.size.height],
      _columns,
      _spacing,
    );

    for (final (index, card) in cards.indexed) {
      _dataOf(card).column = starts.lastIndexWhere((start) => start <= index);
    }
  }

  /// A new one goes into the column of the one before it, the others stay.
  void _addToColumns(List<RenderBox> cards) {
    var column = 0;

    for (final card in cards) {
      final data = _dataOf(card);
      column = _cards.contains(card) ? data.column : column;
      data.column = column;
    }
  }

  static bool _isTypedIn(RenderObject root) {
    if (root is RenderEditable) return root.hasFocus;

    var isTyped = false;
    root.visitChildren((child) => isTyped = isTyped || _isTypedIn(child));

    return isTyped;
  }

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}
