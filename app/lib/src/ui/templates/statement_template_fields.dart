import 'package:material_ui/material_ui.dart' hide Chip;
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../parse/statement_trial.dart';
import '../app_card.dart';
import '../chip.dart';
import '../chip_field.dart';
import '../choice_screen.dart';
import '../labeled_field.dart';
import '../theme.dart';
import 'columns_screen.dart';

/// What the user types in the form of a template of statements.
class StatementInput {
  final name = TextEditingController();

  /// Of a PDF: that of a table is a row of the file.
  final header = TextEditingController();
  final fileName = TextEditingController();
  final balanceAfter = TextEditingController();

  /// After a change that was not made in these fields.
  void show(StatementFields fields) {
    name.text = fields['name'] as String? ?? '';
    header.text = fields['header'] as String? ?? '';
    fileName.text = fields['fileName'] as String? ?? '';
    balanceAfter.text = fields['balanceAfter'] as String? ?? '';
  }

  void dispose() {
    for (final field in [name, header, fileName, balanceAfter]) {
      field.dispose();
    }
  }
}

/// The fields of a template of statements. What nobody has chosen yet says so.
class StatementTemplateFields extends StatelessWidget {
  const StatementTemplateFields({
    required this.input,
    required this.fields,
    required this.trial,
    required this.sampleName,
    required this.isNameNeeded,
    required this.onName,
    required this.onType,
    required this.onChanged,
    super.key,
  });

  final StatementInput input;
  final StatementFields fields;

  /// Null without a file: then its columns are not known.
  final StatementTrial? trial;
  final String? sampleName;

  /// Without it only the header tells what the template is for.
  final bool isNameNeeded;
  final VoidCallback onName;

  /// The other type of the same file.
  final ValueChanged<StatementFileType> onType;
  final ValueChanged<StatementFields> onChanged;

  List<StatementColumn> get _columns => trial?.columns ?? const [];

  bool get _isPdf => fields['fileType'] == StatementFileType.pdf.name;

  /// Null removes a field.
  void _change(StatementFields changes) => onChanged(
    {...fields, ...changes}..removeWhere((_, value) => value == null),
  );

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final wrong = wrongFields(fields);
    final types = trial?.types ?? const [];
    final hasTwo = fields['expense'] != null || fields['income'] != null;
    final hasText = fields['balanceAfter'] != null;
    final hasColumn = fields['balance'] != null;

    /// A text that is wrong, or not there.
    String? markError(String field) => !wrong.contains(field)
        ? null
        : (fields[field] as String? ?? '').isEmpty
        ? texts.statementFieldMissing
        : texts.statementFieldMark;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpace.betweenCards,
        children: [
          LabeledField(
            label: texts.statementFieldName,
            controller: input.name,
            hint: texts.statementFieldNameHint,
            error: input.name.text.trim().length > maxNameLength
                ? texts.statementFieldNameWrong
                : isNameNeeded && input.name.text.trim().isEmpty
                ? texts.statementFieldMissing
                : null,
            onChanged: (_) => onName(),
          ),
          LabeledField.choice(
            label: texts.statementFieldType,
            value: '${fields['fileType']}'.toUpperCase(),
            onTap: types.every((type) => type.name == fields['fileType'])
                ? null
                : () => _handleType(context, types),
          ),
          if (_isPdf)
            LabeledField(
              label: texts.statementFieldPage,
              controller: input.header,
              hint: texts.statementFieldPageHint,
              error: markError('header'),
              isVerbatim: true,
              onChanged: (text) => _change({'header': _typed(text)}),
            )
          else
            LabeledField.choice(
              label: texts.statementFieldHeader,
              value:
                  fields['header'] as String? ?? texts.statementFieldNoHeader,
              error: fields['header'] == null ? null : markError('header'),
              onTap: trial == null ? null : () => _handleHeader(context),
            ),
          LabeledField(
            label: texts.statementFieldFileName,
            controller: input.fileName,
            hint: sampleName == null
                ? texts.statementFieldFileNameHint
                : texts.statementFieldFileNameOf(sampleName!),
            error: !_isPdf && fields['header'] == null
                ? markError('header') ?? markError('fileName')
                : markError('fileName'),
            isVerbatim: true,
            onChanged: (text) => _change({'fileName': _typed(text)}),
          ),
          if (!_isPdf)
            _Pair(
              _choice(context, texts.statementFieldEncoding, 'encoding', const {
                'utf8': 'UTF-8',
                'windows1250': 'Windows-1250',
                'windows1251': 'Windows-1251',
              }, wrong),
              _choice(context, texts.statementFieldSeparator, 'separator', {
                'semicolon': texts.statementSemicolon,
                'comma': texts.statementComma,
                'tab': texts.statementTab,
              }, wrong),
            ),
          _choice(context, texts.statementFieldDecimal, 'decimal', {
            'point': texts.statementPoint,
            'comma': texts.statementComma,
          }, wrong),
          _choice(context, texts.statementFieldDates, 'dateFormat', {
            for (final format in statementDateFormats)
              format: _dateText(texts, format),
          }, wrong),
          _column(context, texts.statementFieldDate, 'date', wrong),
          LabeledField.choice(
            label: texts.statementFieldDescription,
            value: switch (fields['description']) {
              final List<Object?> columns when columns.isNotEmpty => [
                for (final column in columns)
                  columnText(texts, _columns, column! as int),
              ].join('; '),
              _ => texts.choose,
            },
            error: _missing(texts, 'description', wrong),
            onTap: _columns.isEmpty ? null : () => _handleDescription(context),
          ),
          ChipField(
            label: texts.statementFieldAmounts,
            chips: [
              Chip(
                label: texts.statementAmountsOne,
                isSelected: !hasTwo,
                onTap: hasTwo
                    ? () => _change({'expense': null, 'income': null})
                    : () {},
              ),
              Chip(
                label: texts.statementAmountsTwo,
                isSelected: hasTwo,
                // 0 is a column that is not chosen yet.
                onTap: hasTwo
                    ? () {}
                    : () => _change({
                        'amount': null,
                        'sign': null,
                        'expense': 0,
                        'income': 0,
                      }),
              ),
            ],
          ),
          if (hasTwo) ...[
            _column(context, texts.statementFieldExpense, 'expense', wrong),
            _column(context, texts.statementFieldIncome, 'income', wrong),
          ] else ...[
            _column(context, texts.statementFieldAmount, 'amount', wrong),
            if (fields['amount'] != null)
              _chips(texts.statementFieldSign, 'sign', {
                'minusIsExpense': texts.statementSignMinus,
                'plusIsExpense': texts.statementSignPlus,
              }, _missing(texts, 'sign', wrong)),
          ],
          _column(
            context,
            texts.statementFieldCurrency,
            'currency',
            wrong,
            hint: texts.statementFieldCurrencyHint,
          ),
          _column(
            context,
            texts.statementFieldBankId,
            'bankId',
            wrong,
            hint: texts.statementFieldBankIdHint,
          ),
          ChipField(
            label: texts.statementFieldBalance,
            chips: [
              for (final (label, isSelected, changes) in [
                (
                  texts.statementBalanceNone,
                  !hasText && !hasColumn,
                  const <String, Object?>{},
                ),
                (texts.statementBalanceColumn, hasColumn, const {'balance': 0}),
                (
                  texts.statementBalanceText,
                  hasText,
                  const {'balanceAfter': ''},
                ),
              ])
                Chip(
                  label: label,
                  isSelected: isSelected,
                  onTap: isSelected
                      ? () {}
                      : () {
                          input.balanceAfter.clear();
                          _change({
                            'balance': null,
                            'balanceLine': null,
                            'balanceAfter': null,
                            ...changes,
                          });
                        },
                ),
            ],
          ),
          if (hasColumn) ...[
            _column(
              context,
              texts.statementFieldBalanceColumn,
              'balance',
              wrong,
              isOptional: false,
            ),
            _chips(texts.statementFieldBalanceLine, 'balanceLine', {
              'first': texts.statementBalanceFirst,
              'last': texts.statementBalanceLast,
            }, _missing(texts, 'balanceLine', wrong)),
          ],
          if (hasText)
            LabeledField(
              label: texts.statementFieldBalanceAfter,
              controller: input.balanceAfter,
              hint: texts.statementFieldBalanceAfterHint,
              error: markError('balanceAfter'),
              isVerbatim: true,
              onChanged: (text) => _change({'balanceAfter': text.trim()}),
            ),
        ],
      ),
    );
  }

  static String? _typed(String text) =>
      text.trim().isEmpty ? null : text.trim();

  static String? _missing(
    AppLocalizations texts,
    String field,
    Set<String> wrong,
  ) => wrong.contains(field) ? texts.statementFieldMissing : null;

  /// `DD.MM.YYYY` in the letters of the language.
  static String _dateText(AppLocalizations texts, String format) {
    final letters = texts.statementDateLetters;

    return format
        .replaceAll('d', letters[0])
        .replaceAll('M', letters[1])
        .replaceAll('y', letters[2]);
  }

  Widget _chips(
    String label,
    String field,
    Map<String, String> labels,
    String? error,
  ) => ChipField(
    label: label,
    error: error,
    chips: [
      for (final MapEntry(:key, :value) in labels.entries)
        Chip(
          label: value,
          isSelected: fields[field] == key,
          onTap: () => _change({field: key}),
        ),
    ],
  );

  Widget _choice(
    BuildContext context,
    String label,
    String field,
    Map<String, String> labels,
    Set<String> wrong,
  ) {
    final texts = AppLocalizations.of(context);

    return LabeledField.choice(
      label: label,
      value: labels[fields[field]] ?? texts.choose,
      error: _missing(texts, field, wrong),
      onTap: () async {
        final chosen = await _push<String>(
          context,
          ChoiceScreen(
            title: label,
            values: [...labels.keys],
            selected: fields[field] as String?,
            labelOf: (value) => labels[value]!,
          ),
        );

        if (chosen != null) _change({field: chosen});
      },
    );
  }

  /// A choice of one column. With a [hint] or nothing chosen by the template it
  /// can stay without one.
  Widget _column(
    BuildContext context,
    String label,
    String field,
    Set<String> wrong, {
    String? hint,
    bool isOptional = true,
  }) {
    final texts = AppLocalizations.of(context);
    final number = fields[field] as int? ?? 0;
    final none = isOptional && hint != null;

    return LabeledField.choice(
      label: label,
      value: number > 0
          ? columnText(texts, _columns, number)
          : none
          ? texts.statementFieldNone
          : texts.choose,
      hint: hint,
      error: _missing(texts, field, wrong),
      // Its columns are seen only in a file.
      onTap: _columns.isEmpty
          ? null
          : () async {
              final chosen = await _push<String>(
                context,
                ChoiceScreen(
                  title: label,
                  values: [
                    if (none) '0',
                    for (var i = 1; i <= _columns.length; i++) '$i',
                  ],
                  selected: '$number',
                  labelOf: (value) => value == '0'
                      ? texts.statementFieldNone
                      : columnText(texts, _columns, int.parse(value)),
                  noteOf: (_, value) => value == '0'
                      ? ''
                      : samplesText(texts, _columns[int.parse(value) - 1]),
                ),
              );

              if (chosen != null) {
                _change({field: chosen == '0' ? null : int.parse(chosen)});
              }
            },
    );
  }

  static Future<T?> _push<T>(BuildContext context, Widget screen) =>
      Navigator.of(context).push(MaterialPageRoute<T>(builder: (_) => screen));

  Future<void> _handleType(
    BuildContext context,
    List<StatementFileType> types,
  ) async {
    final chosen = await _push<String>(
      context,
      ChoiceScreen(
        title: AppLocalizations.of(context).statementFieldType,
        values: [for (final type in types) type.name],
        selected: fields['fileType'] as String?,
        labelOf: (value) => value.toUpperCase(),
      ),
    );

    if (chosen != null && chosen != fields['fileType']) {
      onType(StatementFileType.values.byName(chosen));
    }
  }

  Future<void> _handleHeader(BuildContext context) async {
    final texts = AppLocalizations.of(context);
    final header = fields['header'] as String? ?? '';
    final chosen = await _push<String>(
      context,
      ChoiceScreen(
        title: texts.statementFieldHeader,
        values: [...trial!.headers, ''],
        selected: header,
        labelOf: (value) =>
            value.isEmpty ? texts.statementFieldNoHeader : value,
      ),
    );

    if (chosen != null) _change({'header': _typed(chosen)});
  }

  Future<void> _handleDescription(BuildContext context) async {
    final chosen = await _push<List<int>>(
      context,
      ColumnsScreen(
        columns: _columns,
        chosen: (fields['description'] as List<Object?>? ?? const []).cast(),
      ),
    );

    if (chosen != null) _change({'description': chosen});
  }
}

/// Two fields side by side, one under the other with a large font.
class _Pair extends StatelessWidget {
  const _Pair(this.first, this.second);

  final Widget first;
  final Widget second;

  @override
  Widget build(BuildContext context) =>
      MediaQuery.textScalerOf(context).scale(1) > 1.2
      ? Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSpace.betweenCards,
          children: [first, second],
        )
      : Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: AppSpace.inline,
          children: [
            Expanded(child: first),
            Expanded(child: second),
          ],
        );
}
