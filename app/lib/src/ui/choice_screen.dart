import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import 'app_card.dart';
import 'card_columns.dart';
import 'control.dart';
import 'labeled_field.dart';
import 'screen_layout.dart';
import 'theme.dart';
import 'whole_words.dart';

/// A long list with a search. Closes with the chosen value.
class ChoiceScreen extends StatefulWidget {
  const ChoiceScreen({
    required this.title,
    required this.values,
    required this.selected,
    required this.labelOf,
    this.noteOf,
    this.searchOf,
    this.searchHint,
    this.hasSearch = true,
    super.key,
  });

  final String title;
  final List<String> values;
  final String? selected;
  final String Function(String value) labelOf;

  /// Under the label.
  final String Function(BuildContext context, String value)? noteOf;

  /// Where the search looks, the label by default.
  final String Function(String value)? searchOf;
  final String? searchHint;

  /// Not for a few values.
  final bool hasSearch;

  @override
  State<ChoiceScreen> createState() => _ChoiceScreenState();
}

class _ChoiceScreenState extends State<ChoiceScreen> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  List<String> get _found {
    final text = _search.text.trim().toLowerCase();
    final searchOf = widget.searchOf ?? widget.labelOf;

    return [
      for (final value in widget.values)
        if (searchOf(value).toLowerCase().contains(text)) value,
    ];
  }

  void _handleSubmit(String _) {
    if (_found case [final only]) Navigator.of(context).pop(only);
  }

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final found = _found;
    final blocks = blocksOf(found);

    return Scaffold(
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpace.screenEdge,
                vertical: AppSpace.cardPadding,
              ),
              sliver: SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: AppSpace.betweenCards,
                  children: [
                    BackHeader(title: widget.title),
                    if (widget.hasSearch)
                      AppCard(
                        child: LabeledField(
                          label: texts.search,
                          controller: _search,
                          hint: widget.searchHint,
                          isVerbatim: true,
                          textInputAction: TextInputAction.done,
                          onChanged: (_) => setState(() {}),
                          onSubmitted: _handleSubmit,
                        ),
                      ),
                    if (found.isEmpty)
                      AtMost(
                        width: AtMost.field,
                        child: Text(
                          texts.searchNothing,
                          textAlign: TextAlign.center,
                        ),
                      ),
                  ],
                ),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpace.screenEdge,
              ),
              sliver: SliverList.separated(
                itemCount: blocks.length,
                // In columns the order goes back to the first one here.
                separatorBuilder: (_, _) => LayoutBuilder(
                  builder: (context, constraints) {
                    final columns = columnsFor(
                      constraints.maxWidth + 2 * AppSpace.screenEdge,
                      textScaleOf(context),
                      found.length,
                    );

                    return columns == 1
                        ? const SizedBox.shrink()
                        : const Divider(height: 2 * AppSpace.betweenFields);
                  },
                ),
                itemBuilder: (context, index) => CardColumns(
                  spacing: 0,
                  children: [
                    for (final value in blocks[index])
                      ChoiceOption(
                        key: ValueKey(value),
                        label: widget.labelOf(value),
                        note: widget.noteOf?.call(context, value),
                        isSelected: value == widget.selected,
                        onTap: () => Navigator.of(context).pop(value),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A line of the list.
class ChoiceOption extends StatelessWidget {
  const ChoiceOption({
    required this.label,
    required this.note,
    required this.isSelected,
    required this.onTap,
    this.isStep = false,
    this.hasMark = false,
    super.key,
  });

  final String label;
  final String? note;
  final bool isSelected;
  final VoidCallback? onTap;

  /// It opens another screen.
  final bool isStep;

  /// Also while it is not chosen: where nothing may be chosen yet, it is seen
  /// that something is.
  final bool hasMark;

  @override
  Widget build(BuildContext context) => Control(
    onTap: onTap,
    isSelected: isStep && !isSelected ? null : isSelected,
    padding: const EdgeInsets.symmetric(
      horizontal: AppSpace.cardPadding,
      vertical: AppSpace.inline,
    ),
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Builder(
                builder: (context) => WholeWords(
                  label,
                  style: DefaultTextStyle.of(context).style,
                ),
              ),
              if (note case final note?)
                WholeWords(
                  note,
                  style: Theme.of(context).textTheme.bodySmall!.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
            ],
          ),
        ),
        if (hasMark)
          Icon(
            isSelected
                ? Icons.radio_button_checked_rounded
                : Icons.radio_button_unchecked_rounded,
          )
        else if (isSelected)
          const Icon(Icons.check_rounded),
        if (isStep) const Icon(Icons.chevron_right_rounded),
      ],
    ),
  );
}
