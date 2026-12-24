import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import 'app_card.dart';
import 'labeled_field.dart';
import 'screen_layout.dart';
import 'theme.dart';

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
                    itemBuilder: (context, index) => _Option(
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

class _Option extends StatelessWidget {
  const _Option({
    required this.label,
    required this.note,
    required this.isSelected,
    required this.onTap,
  });

  final String label;
  final String? note;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Semantics(
      button: true,
      selected: isSelected,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: const BorderRadius.all(AppRadius.inner),
          child: Container(
            constraints: const BoxConstraints(minHeight: AppSize.touchTarget),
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
                      Text(label, style: Theme.of(context).textTheme.bodyLarge),
                      if (note case final note?)
                        Text(
                          note,
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurfaceVariant,
                              ),
                        ),
                    ],
                  ),
                ),
                if (isSelected) const Icon(Icons.check_rounded),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
