import 'package:material_ui/material_ui.dart' hide Chip;

import '../../../l10n/app_localizations.dart';
import '../app_card.dart';
import '../chip.dart';
import '../chip_field.dart';
import '../screen_layout.dart';
import '../theme.dart';
import '../tone.dart';
import '../warning_block.dart';

/// What a form gets from [ChangeScope].
typedef Scope = ({
  /// Shown above everything else.
  Widget question,
  TypedAmount typed,
});

/// The amount that the user has typed: the next form begins with it.
class TypedAmount {
  /// Null: the one of the form.
  String? text;
}

/// Something that can be changed about an item.
typedef ScopeOption = ({String label, Widget Function(Scope scope) form});

/// Asks what to change about an item, only the open period or the plan, before
/// its form is shown (UC-10).
class ChangeScope extends StatefulWidget {
  const ChangeScope({
    required this.title,
    required this.once,
    required this.plan,
    this.note,
    super.key,
  });

  /// The name of the item.
  final String title;

  /// Changes only the open period. A payment can have several days in it.
  final List<ScopeOption> once;
  final ScopeOption plan;

  /// How the item differs from the plan already.
  final String? note;

  @override
  State<ChangeScope> createState() => _ChangeScopeState();
}

class _ChangeScopeState extends State<ChangeScope> {
  /// Null: not chosen yet. The plan is the last one.
  int? _chosen;
  final _typed = TypedAmount();

  @override
  Widget build(BuildContext context) {
    final ChangeScope(:title, :once, :plan) = widget;
    final options = [...once, plan];
    final question = _question(context, options);

    return switch (_chosen) {
      null => ScreenLayout(
        header: BackHeader(title: title),
        children: [question],
      ),
      final chosen => KeyedSubtree(
        key: ValueKey(chosen),
        child: options[chosen].form((question: question, typed: _typed)),
      ),
    };
  }

  Widget _question(BuildContext context, List<ScopeOption> options) {
    final texts = AppLocalizations.of(context);
    final isOnce = switch (_chosen) {
      null => false,
      final chosen => chosen < widget.once.length,
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpace.betweenCards,
      children: [
        // The form of this time says more.
        if (widget.note case final note? when !isOnce)
          WarningBlock(
            tone: Tone.info,
            title: note,
            actions: [
              TextButton(
                onPressed: () => setState(() => _chosen = 0),
                child: Text(texts.scopeShow),
              ),
            ],
          ),
        AppCard(
          child: ChipField(
            label: texts.scopeWhat,
            chips: [
              for (final (index, (:label, form: _)) in options.indexed)
                Chip(
                  label: label,
                  isSelected: index == _chosen,
                  onTap: () => setState(() => _chosen = index),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
