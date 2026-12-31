import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import 'app_card.dart';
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

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 390),
            child: CustomScrollView(
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpace.screenEdge,
                    vertical: AppSpace.cardPadding,
                  ),
                  sliver: SliverToBoxAdapter(
                    child: Column(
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
                        if (found.isEmpty) Text(texts.searchNothing),
                      ],
                    ),
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpace.screenEdge,
                  ),
                  sliver: SliverList.builder(
                    itemCount: found.length,
                    itemBuilder: (context, index) => ChoiceOption(
                      label: widget.labelOf(found[index]),
                      note: widget.noteOf?.call(context, found[index]),
                      isSelected: found[index] == widget.selected,
                      onTap: () => Navigator.of(context).pop(found[index]),
                    ),
                  ),
                ),
              ],
            ),
          ),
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
