import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../parse/statement_trial.dart';
import '../app_card.dart';
import '../card_columns.dart';
import '../choice_screen.dart';
import '../screen_layout.dart';

/// `column 2, Text`.
String columnText(
  AppLocalizations texts,
  List<StatementColumn> columns,
  int number,
) => switch (columns.elementAtOrNull(number - 1)?.name) {
  final name? when name.isNotEmpty => texts.statementColumnNamed(number, name),
  _ => texts.statementColumn(number),
};

/// What stands in the column, so that nobody has to count it in the file.
String samplesText(AppLocalizations texts, StatementColumn column) =>
    column.samples.isEmpty
    ? texts.statementColumnEmpty
    : column.samples.join(' · ');

/// Chooses the columns whose texts make the description, in the order of the
/// taps. Closes with them.
class ColumnsScreen extends StatefulWidget {
  const ColumnsScreen({required this.columns, required this.chosen, super.key});

  final List<StatementColumn> columns;
  final List<int> chosen;

  /// The template takes no more.
  static const max = 5;

  @override
  State<ColumnsScreen> createState() => _ColumnsScreenState();
}

class _ColumnsScreenState extends State<ColumnsScreen> {
  late final _chosen = [...widget.chosen];

  void _handleTap(int number) => setState(() {
    if (!_chosen.remove(number)) _chosen.add(number);
  });

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final columns = widget.columns;

    return ScreenLayout(
      header: BackHeader(title: texts.statementFieldDescription),
      actions: [
        MainButton(
          label: texts.statementColumnsDone,
          onPressed: _chosen.isEmpty
              ? null
              : () => Navigator.of(context).pop(_chosen),
        ),
      ],
      notice: AtMost(
        width: AtMost.line,
        child: Text(texts.statementFieldDescriptionText),
      ),
      children: [
        AppCard(
          hasRows: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (index, column) in columns.indexed)
                ChoiceOption(
                  label: columnText(texts, columns, index + 1),
                  note: samplesText(texts, column),
                  isSelected: _chosen.contains(index + 1),
                  onTap:
                      _chosen.length < ColumnsScreen.max ||
                          _chosen.contains(index + 1)
                      ? () => _handleTap(index + 1)
                      : null,
                ),
            ],
          ),
        ),
      ],
    );
  }
}
