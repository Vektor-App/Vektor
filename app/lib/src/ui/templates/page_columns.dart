import 'dart:math';

import 'package:material_ui/material_ui.dart' hide Chip;

import '../../../l10n/app_localizations.dart';
import '../../import/pdf_reader.dart';
import '../../parse/statement_trial.dart';
import '../app_card.dart';
import '../card_columns.dart';
import '../chip.dart';
import '../screen_layout.dart';
import '../theme.dart';
import '../whole_words.dart';
import 'columns_screen.dart';

/// The [fields] with a column more after the column [at] when [by] is 1, or
/// without the column [at] when it is -1. The others keep their meaning.
StatementFields shiftColumns(StatementFields fields, int at, int by) {
  int? shifted(Object? column) => switch (column) {
    final int column when column > at => column + by,
    final int column when column == at && by < 0 => null,
    final int column => column,
    _ => null,
  };

  final result = {...fields};
  for (final field in const [
    'date',
    'amount',
    'expense',
    'income',
    'currency',
    'bankId',
    'balance',
  ]) {
    if (!fields.containsKey(field)) continue;

    if (shifted(fields[field]) case final column?) {
      result[field] = column;
    } else {
      result.remove(field);
    }
  }
  if (fields['description'] case final List<Object?> columns) {
    result['description'] = [for (final column in columns) ?shifted(column)];
  }
  if (!result.containsKey('balance')) result.remove('balanceLine');
  if (!result.containsKey('amount')) result.remove('sign');

  // One of two columns alone means nothing: 0 is one that is not chosen yet.
  if (fields.containsKey('expense')) {
    result['expense'] ??= 0;
    result['income'] ??= 0;
  }

  return result;
}

/// The table of a page with the lines between its columns. A line is dragged, or
/// moved with the buttons.
class PageColumns extends StatefulWidget {
  const PageColumns({
    required this.page,
    required this.top,
    required this.columns,
    required this.fields,
    required this.onChanged,
    super.key,
  });

  final PdfPage page;

  /// Of the first row with a day.
  final double top;
  final List<StatementColumn> columns;
  final StatementFields fields;
  final ValueChanged<StatementFields> onChanged;

  @override
  State<PageColumns> createState() => _PageColumnsState();
}

class _PageColumnsState extends State<PageColumns> {
  /// How far one press of a button moves a line, in points.
  static const _step = 5;

  /// Of the page around the first row with a day, in points.
  static const _above = 26.0;
  static const _height = 150.0;

  /// Below it, with the font of the user, the texts are too small to read: then
  /// the page scrolls.
  static const _minScale = 1.1;

  /// Beside the texts, in points.
  static const _margin = 8;

  final _scroll = ScrollController();

  var _selected = 0;

  /// The line under the finger, null when nothing is dragged.
  ({int index, double x})? _dragged;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  List<int> get _starts =>
      (widget.fields['columnStarts'] as List<Object?>? ?? const []).cast();

  void _changeStarts(List<int> starts, [StatementFields? fields]) =>
      widget.onChanged({...fields ?? widget.fields, 'columnStarts': starts});

  /// On a narrow screen a part of the table is beside what is seen.
  void _handleSelect(int index) {
    setState(() => _selected = index);
    final position = _scroll.position;
    position.jumpTo(
      position.maxScrollExtent * index / max(1, _starts.length - 1),
    );
  }

  /// Between its neighbours and on the page.
  int _allowed(int index, double x) {
    final starts = _starts;
    final least = index == 0 ? 0 : starts[index - 1] + 1;
    final most = index + 1 == starts.length
        ? widget.page.width.floor()
        : starts[index + 1] - 1;

    return x.round().clamp(least, max(least, most));
  }

  void _handleMove(int index, double x) =>
      _changeStarts([..._starts]..[index] = _allowed(index, x));

  void _handleDragEnd() {
    final dragged = _dragged;
    if (dragged == null) return;

    setState(() => _dragged = null);
    _handleMove(dragged.index, dragged.x);
  }

  void _handleSplit(int index) {
    final starts = _starts;
    final end = index + 1 == starts.length
        ? widget.page.width.floor()
        : starts[index + 1];

    _changeStarts(
      [...starts]..insert(index + 1, (starts[index] + end) ~/ 2),
      shiftColumns(widget.fields, index + 1, 1),
    );
  }

  void _handleJoin(int index) {
    setState(() => _selected = index - 1);
    _changeStarts(
      [..._starts]..removeAt(index),
      shiftColumns(widget.fields, index + 1, -1),
    );
  }

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final starts = _starts;
    final PageColumns(:page, :columns) = widget;
    final ThemeData(:colorScheme, :textTheme) = Theme.of(context);
    final muted = textTheme.bodySmall?.copyWith(
      color: colorScheme.onSurfaceVariant,
    );
    if (starts.isEmpty) return const SizedBox.shrink();

    final selected = min(_selected, starts.length - 1);
    final end = selected + 1 == starts.length
        ? page.width.floor()
        : starts[selected + 1];

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpace.betweenFields,
        children: [
          Semantics(
            header: true,
            child: WholeWords(
              texts.statementPageTitle,
              style: textTheme.titleMedium!,
            ),
          ),
          // The chips and the buttons below do the same.
          ExcludeSemantics(child: _buildPage(starts, selected)),
          AtMost.of(Text(texts.statementPageText, style: muted)),
          Wrap(
            spacing: AppSpace.inline,
            runSpacing: AppSpace.inline,
            children: [
              for (var i = 0; i < starts.length; i++)
                Chip(
                  label: texts.statementColumn(i + 1),
                  isSelected: i == selected,
                  onTap: () => _handleSelect(i),
                ),
            ],
          ),
          if (columns.elementAtOrNull(selected) case final column?)
            AtMost.of(
              Text(texts.statementColumnHas(samplesText(texts, column))),
            ),
          Wrap(
            spacing: AppSpace.inline,
            runSpacing: AppSpace.inline,
            children: [
              for (final (label, onPressed) in [
                (
                  texts.statementPageLeft,
                  _allowed(selected, starts[selected] - 1) == starts[selected]
                      ? null
                      : () => _handleMove(
                          selected,
                          (starts[selected] - _step).toDouble(),
                        ),
                ),
                (
                  texts.statementPageRight,
                  _allowed(selected, starts[selected] + 1) == starts[selected]
                      ? null
                      : () => _handleMove(
                          selected,
                          (starts[selected] + _step).toDouble(),
                        ),
                ),
                (
                  texts.statementPageAdd,
                  end - starts[selected] < 2
                      ? null
                      : () => _handleSplit(selected),
                ),
                (
                  texts.statementPageRemove,
                  selected == 0 ? null : () => _handleJoin(selected),
                ),
              ])
                SecondaryButton(label: label, onPressed: onPressed),
            ],
          ),
          Wrap(
            spacing: AppSpace.inline,
            runSpacing: AppSpace.inline,
            children: [
              for (final (label, fields) in _roles(texts, selected + 1))
                Chip(
                  label: label,
                  isSelected: _isOf(fields),
                  onTap: () => widget.onChanged({...widget.fields, ...fields}),
                ),
            ],
          ),
        ],
      ),
    );
  }

  /// What the column can be, and the fields that say it.
  List<(String, StatementFields)> _roles(AppLocalizations texts, int column) =>
      [
        (texts.statementFieldDate, {'date': column}),
        (
          texts.statementFieldDescription,
          {
            'description': [column],
          },
        ),
        // Two of them have their own fields below.
        if (widget.fields['expense'] == null)
          (texts.statementFieldAmount, {'amount': column}),
        if (widget.fields['balanceAfter'] == null)
          (texts.statementFieldBalance, {'balance': column}),
      ];

  bool _isOf(StatementFields fields) {
    final MapEntry(:key, :value) = fields.entries.single;
    final now = widget.fields[key];

    return now is List
        ? now.contains((value! as List<int>).single)
        : now == value;
  }

  Widget _buildPage(List<int> starts, int selected) => LayoutBuilder(
    builder: (context, constraints) {
      final colorScheme = Theme.of(context).colorScheme;
      final PageColumns(:page, :top) = widget;
      final from = max(0, top - _above).toDouble();
      final runs = page.runs.where(
        (run) => run.top >= from && run.bottom < from + _height,
      );
      final left = max(
        0,
        runs.map((run) => run.left).fold<num>(starts.first, min) - _margin,
      ).toDouble();
      final end = min(
        page.width,
        runs.map((run) => run.right).fold<num>(starts.last, max) + _margin,
      );
      final width = end - left;
      final scale = max(
        MediaQuery.textScalerOf(context).scale(_minScale),
        constraints.maxWidth / width,
      );
      final isWider = width * scale > constraints.maxWidth + 1;
      double xOf(int index) =>
          ((_dragged?.index == index ? _dragged!.x : starts[index]) - left) *
          scale;
      final right = selected + 1 == starts.length
          ? width * scale
          : xOf(selected + 1);

      final table = ClipRRect(
        borderRadius: const BorderRadius.all(AppRadius.inner),
        child: ColoredBox(
          color: Theme.of(context).scaffoldBackgroundColor,
          child: RawScrollbar(
            controller: _scroll,
            thumbVisibility: isWider,
            thumbColor: colorScheme.primary,
            radius: AppRadius.inner,
            child: SingleChildScrollView(
              controller: _scroll,
              scrollDirection: Axis.horizontal,
              child: SizedBox(
                width: width * scale,
                height: _height * scale,
                child: Stack(
                  children: [
                    Positioned(
                      left: xOf(selected),
                      width: max(0, right - xOf(selected)),
                      top: 0,
                      bottom: 0,
                      child: ColoredBox(color: colorScheme.primaryContainer),
                    ),
                    for (final run in runs)
                      Positioned(
                        left: (run.left - left) * scale,
                        width: (run.right - run.left) * scale,
                        top: (run.top - from) * scale - 2,
                        height: (run.bottom - run.top) * scale + 4,
                        child: FittedBox(
                          child: Text(
                            run.text,
                            textScaler: TextScaler.noScaling,
                          ),
                        ),
                      ),
                    for (var i = 0; i < starts.length; i++)
                      Positioned(
                        left: i == 0 ? 0 : xOf(i - 1),
                        width: max(0, xOf(i) - (i == 0 ? 0 : xOf(i - 1))),
                        top: 0,
                        bottom: 0,
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: i == 0
                              ? null
                              : () => setState(() => _selected = i - 1),
                        ),
                      ),
                    Positioned(
                      left: xOf(starts.length - 1),
                      right: 0,
                      top: 0,
                      bottom: 0,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () =>
                            setState(() => _selected = starts.length - 1),
                      ),
                    ),
                    for (var i = 0; i < starts.length; i++)
                      Positioned(
                        left: xOf(i) - AppSize.touchTarget / 2,
                        width: AppSize.touchTarget,
                        top: 0,
                        bottom: 0,
                        child: GestureDetector(
                          key: ValueKey(i),
                          behavior: HitTestBehavior.opaque,
                          onHorizontalDragStart: (_) => setState(() {
                            _selected = i;
                            _dragged = (index: i, x: starts[i].toDouble());
                          }),
                          onHorizontalDragUpdate: (details) => setState(() {
                            _dragged = (
                              index: i,
                              x: _dragged!.x + details.delta.dx / scale,
                            );
                          }),
                          onHorizontalDragEnd: (_) => _handleDragEnd(),
                          onHorizontalDragCancel: () =>
                              setState(() => _dragged = null),
                          child: Center(
                            child: CustomPaint(
                              size: Size(3, _height * scale),
                              painter: _DashedLine(colorScheme.primary),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );

      return isWider
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSpace.inline,
              children: [
                Text(
                  AppLocalizations.of(context).statementPageWide,
                  style: Theme.of(context).textTheme.bodyMedium
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                table,
              ],
            )
          : table;
    },
  );
}

class _DashedLine extends CustomPainter {
  const _DashedLine(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    for (var y = 0.0; y < size.height; y += 8) {
      canvas.drawRect(
        Rect.fromLTWH(0, y, size.width, 5),
        Paint()..color = color,
      );
    }
  }

  @override
  bool shouldRepaint(_DashedLine oldDelegate) => color != oldDelegate.color;
}
