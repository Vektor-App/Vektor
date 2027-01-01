import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import 'theme.dart';

/// The content has room for two columns from this width on.
const _twoColumnsFrom = 800.0;

/// Opens the [DayGrid]: at the field of [context], on a narrow window from the
/// bottom of the screen. Null when it is closed without a tap on a day.
Future<int?> pickDayOfMonth(
  BuildContext context, {
  int? selected,
  int days = 31,
}) {
  final grid = DayGrid(selected: selected, days: days);

  if (MediaQuery.sizeOf(context).width <
      MediaQuery.textScalerOf(context).scale(_twoColumnsFrom)) {
    return showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => SafeArea(child: Center(heightFactor: 1, child: grid)),
    );
  }

  final box = context.findRenderObject()! as RenderBox;
  final field = box.localToGlobal(Offset.zero) & box.size;

  return showGeneralDialog<int>(
    context: context,
    barrierDismissible: true,
    barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
    pageBuilder: (context, _, _) =>
        NotificationListener<SizeChangedLayoutNotification>(
          // The field moves with the window, the panel does not.
          onNotification: (_) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (context.mounted && ModalRoute.isCurrentOf(context)!) {
                Navigator.of(context).pop();
              }
            });

            return true;
          },
          child: SizeChangedLayoutNotifier(
            child: CustomSingleChildLayout(
              delegate: _AtField(field),
              child: Semantics(
                scopesRoute: true,
                namesRoute: true,
                explicitChildNodes: true,
                label: MaterialLocalizations.of(context).dialogLabel,
                child: Material(
                  color: Theme.of(context).colorScheme.surface,
                  borderRadius: const BorderRadius.all(AppRadius.card),
                  child: grid,
                ),
              ),
            ),
          ),
        ),
  );
}

/// The numbers of a month without the days of the week. A tap closes the panel
/// with the day.
class DayGrid extends StatelessWidget {
  const DayGrid({required this.selected, required this.days, super.key});

  /// Null until it is chosen.
  final int? selected;
  final int days;

  static const _inRow = 7;

  @override
  Widget build(BuildContext context) {
    const size = AppSize.touchTarget;
    final scaled = MediaQuery.textScalerOf(context).scale(size);

    return LayoutBuilder(
      builder: (context, constraints) {
        final BoxConstraints(:maxWidth, :maxHeight) = constraints;
        // The days of a narrow phone take the room of the edges.
        final edge = ((maxWidth - _inRow * size) / 2)
            .clamp(0, AppSpace.cardPadding)
            .toDouble();
        final side = min(max(size, scaled), (maxWidth - 2 * edge) / _inRow);

        // On a low screen there is room above for the tap that closes it.
        final room = maxHeight - size - AppSpace.cardPadding;
        final isWhole =
            (days / _inRow).ceil() * side + AppSpace.cardPadding <= room;

        final scrolled = SingleChildScrollView(
          padding: EdgeInsets.symmetric(
            horizontal: edge,
            vertical: AppSpace.cardPadding,
          ),
          // In a browser they would scroll.
          child: Shortcuts(
            shortcuts: const {
              SingleActivator(LogicalKeyboardKey.arrowLeft):
                  DirectionalFocusIntent(TraversalDirection.left),
              SingleActivator(LogicalKeyboardKey.arrowRight):
                  DirectionalFocusIntent(TraversalDirection.right),
              SingleActivator(LogicalKeyboardKey.arrowUp):
                  DirectionalFocusIntent(TraversalDirection.up),
              SingleActivator(LogicalKeyboardKey.arrowDown):
                  DirectionalFocusIntent(TraversalDirection.down),
            },
            // Two digits fit, and one digit is not larger than they are.
            child: MediaQuery.withClampedTextScaling(
              maxScaleFactor: 1.5 * side / size,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (var first = 1; first <= days; first += _inRow)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (
                          var day = first;
                          day < first + _inRow && day <= days;
                          day++
                        )
                          SizedBox.square(
                            dimension: side,
                            child: _Day(
                              day: day,
                              days: days,
                              isSelected: day == selected,
                              isFirstFocused: day == (selected ?? 1),
                            ),
                          ),
                      ],
                    ),
                ],
              ),
            ),
          ),
        );
        if (isWhole) return scrolled;

        // Half a row at the end shows that there are more.
        final rows = max(0, (room / side - 0.5).floor()) + 0.5;

        return SizedBox(
          height: AppSpace.cardPadding + rows * side,
          child: scrolled,
        );
      },
    );
  }
}

class _Day extends StatelessWidget {
  const _Day({
    required this.day,
    required this.days,
    required this.isSelected,
    required this.isFirstFocused,
  });

  final int day;
  final int days;
  final bool isSelected;

  /// The arrows begin here.
  final bool isFirstFocused;

  /// At an edge it would go to another row or column.
  void _handleArrow(DirectionalFocusIntent intent) {
    const inRow = DayGrid._inRow;
    final hasNext = switch (intent.direction) {
      TraversalDirection.left => day % inRow != 1,
      TraversalDirection.right => day % inRow != 0 && day < days,
      TraversalDirection.up => day > inRow,
      TraversalDirection.down => day + inRow <= days,
    };

    if (hasNext) primaryFocus!.focusInDirection(intent.direction);
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData(:colorScheme, :textTheme) = Theme.of(context);
    final colors = isSelected
        ? controlStyle(
            colorScheme,
            content: colorScheme.onPrimary,
            fill: colorScheme.primary,
          )
        : controlStyle(
            colorScheme,
            content: colorScheme.onSurface,
            layer: colorScheme.primary,
          );

    return MergeSemantics(
      child: Semantics(
        selected: isSelected,
        child: Actions(
          actions: {
            DirectionalFocusIntent: CallbackAction<DirectionalFocusIntent>(
              onInvoke: (intent) => _handleArrow(intent),
            ),
          },
          child: TextButton(
            onPressed: () => Navigator.of(context).pop(day),
            // After a touch its ring would look like a choice.
            autofocus:
                isFirstFocused &&
                FocusManager.instance.highlightMode ==
                    FocusHighlightMode.traditional,
            style: colors.merge(
              TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpace.inline,
                ),
                shape: const RoundedRectangleBorder(
                  borderRadius: BorderRadius.all(AppRadius.chip),
                ),
                textStyle: textTheme.bodyLarge,
              ),
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                '$day',
                semanticsLabel: AppLocalizations.of(context).dayOfMonth('$day'),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Under the [field], above it when there is no room.
class _AtField extends SingleChildLayoutDelegate {
  const _AtField(this.field);

  final Rect field;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      constraints.loosen();

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final left = min(field.left, size.width - childSize.width);
    final under = field.bottom + AppSpace.inline;

    return Offset(
      left,
      under + childSize.height <= size.height
          ? under
          : max(0, field.top - AppSpace.inline - childSize.height),
    );
  }

  @override
  bool shouldRelayout(_AtField oldDelegate) => field != oldDelegate.field;
}
