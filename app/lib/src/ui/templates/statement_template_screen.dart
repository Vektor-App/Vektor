import 'dart:convert';

import 'package:material_ui/material_ui.dart' hide Chip;
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../import/container_unpacker.dart';
import '../../import/pdf_reader.dart';
import '../../import/statement_import.dart';
import '../../local/user_data.dart';
import '../../parse/parse_runner.dart';
import '../../parse/statement_parser.dart';
import '../../parse/statement_trial.dart';
import '../app_card.dart';
import '../card_columns.dart';
import '../chip.dart';
import '../command_form.dart';
import '../control.dart';
import '../done_message.dart';
import '../import/statement_text.dart';
import '../labeled_field.dart';
import '../leave_form_screen.dart';
import '../screen_layout.dart';
import '../theme.dart';
import '../tone.dart';
import '../warning_block.dart';
import '../whole_words.dart';
import 'delete_template_screen.dart';
import 'export_screen.dart';
import 'page_columns.dart';
import 'statement_sample_screen.dart';
import 'statement_template_fields.dart';
import 'statement_trial_card.dart';

/// The trial is null when there is nothing to read in the file.
typedef TriedStatement = ({StatementTrial? trial, UnreadableReason? failure});

/// Tries the [fields] on the [sample], or makes the first ones from it.
Future<TriedStatement> tryStatement(
  ParseRunner parser,
  StatementSample sample, {
  StatementFields? fields,
  StatementFileType? type,
}) async {
  try {
    return (
      trial: await parser.run(
        StatementTrialTask(
          sample.unpacked.files,
          fileName: sample.fileName,
          currency: sample.currency,
          today: sample.today,
          fields: fields,
          type: type,
        ),
        StatementParser.parseTimeout,
      ),
      failure: null,
    );
  } on ParseTimeout {
    return (trial: null, failure: UnreadableReason.timeout);
  } on ParseFailed {
    return (trial: null, failure: UnreadableReason.failed);
  }
}

/// A template for statements: what it reads in a file of the user, its fields,
/// and the same as text (UC-17). Closes with the id of the saved one.
class StatementTemplateScreen extends StatefulWidget {
  const StatementTemplateScreen({
    required this.data,
    required this.parser,
    required this.currency,
    this.id,
    this.template,
    this.sample,
    this.tried,
    super.key,
  }) : assert(
         template != null || tried != null,
         'A new template is made from a file',
       ),
       assert((sample == null) == (tried == null), 'A file is tried first');

  final UserData data;
  final ParseRunner parser;

  /// Of the accounts.
  final Currency currency;

  /// Null for a new one.
  final String? id;
  final StatementTemplate? template;

  /// A file of the user.
  final StatementSample? sample;

  /// The [sample] with the [template], or with what the file says itself.
  final TriedStatement? tried;

  @override
  State<StatementTemplateScreen> createState() =>
      _StatementTemplateScreenState();
}

class _StatementTemplateScreenState extends State<StatementTemplateScreen> {
  late var _sample = widget.sample;

  /// The last answer, also while the next one is on its way.
  late var _tried = widget.tried;
  late StatementFields _fields = _firstFields;
  late final _input = StatementInput()..show(_fields);
  final _json = TextEditingController();
  var _isText = false;
  var _isReading = false;

  /// Something has changed since the reading began.
  var _isOld = false;

  /// Of the fields that are to be made from the file anew.
  StatementFileType? _newType;

  /// What was not filled in when the file was opened, with the name. It stays
  /// at the top when it is: what somebody types in does not move.
  late final _asked = {StatementPart.name, ..._partsToFill};
  var _hasMore = false;

  /// What is wrong in the text. Then [_fields] are the last right ones.
  String? _jsonError;
  String? _savedId;

  /// How many columns a table has is not taken from somebody else's template.
  StatementFields get _firstFields =>
      {
        ...?widget.tried?.trial?.fields ?? widget.template?.toJson(),
        'name': ?widget.template?.name,
      }..removeWhere(
        (field, _) =>
            field == 'columnCount' && widget.id == null && widget.tried == null,
      );

  @override
  void dispose() {
    _input.dispose();
    _json.dispose();
    super.dispose();
  }

  void _handleName() => setState(() {
    final name = _input.name.text.trim();
    _fields = {..._fields}..remove('name');
    if (name.isNotEmpty) _fields['name'] = name;
  });

  void _change(StatementFields fields) {
    setState(() => _fields = _sample == null ? _withCount(fields) : fields);
    _tryAgain();
  }

  /// Without a file only that of the saved template is known, and only for a
  /// table that is read in the same way.
  StatementFields _withCount(StatementFields fields) {
    final saved = widget.id == null ? null : widget.template?.toJson();
    final isSame =
        saved != null &&
        fields['header'] == null &&
        fields['separator'] == saved['separator'] &&
        fields['encoding'] == saved['encoding'];

    return {
      for (final MapEntry(:key, :value) in fields.entries)
        if (key != 'columnCount') key: value,
      if (isSame) 'columnCount': ?saved['columnCount'],
    };
  }

  /// One reading at a time: a large file takes seconds, and somebody types.
  Future<void> _tryAgain() async {
    _isOld = true;
    if (_isReading) return;

    while (_isOld && mounted) {
      final sample = _sample;
      if (sample == null) return;

      _isOld = false;
      setState(() => _isReading = true);
      final type = _newType;
      final isNew = type != null || _tried == null;
      _newType = null;
      final tried = await tryStatement(
        widget.parser,
        sample,
        fields: type == null ? ({..._fields}..remove('name')) : null,
        type: type,
      );
      if (!mounted) return;
      // It is about the file before: the next reading is of this one.
      if (sample != _sample) continue;

      setState(() {
        _isReading = false;
        _tried = tried;
        final fields = tried.trial?.fields;
        if (fields == null || _isOld) return;

        _fields = {...fields, 'name': ?_fields['name']};
        if (type != null) _show();
        if (isNew) _asked.addAll(_partsToFill);
      });
    }
  }

  void _show() {
    _input.show(_fields);
    _json.text = const JsonEncoder.withIndent('  ').convert(_fields);
    _jsonError = null;
  }

  void _handleTab({required bool isText}) => setState(() {
    _isText = isText;
    _show();
  });

  void _handleJson(String text) {
    final texts = AppLocalizations.of(context);

    if (utf8.encode(text).length > maxTemplateBytes) {
      return setState(() => _jsonError = texts.templateJsonWrong);
    }

    try {
      final template = Template.fromJson(
        jsonDecode(text),
        const JsonPlace('template', strict: true),
      );
      if (template is! StatementTemplate) {
        throw const JsonPlace('template.kind').invalid();
      }

      _jsonError = null;
      final fields = template.toJson()..remove('columnCount');
      _change({
        ...fields,
        if (template.header == null) 'columnCount': ?_fields['columnCount'],
      });
    } on FormatException {
      setState(() => _jsonError = texts.templateJsonWrong);
    } on DomainError catch (error) {
      final field = '${error.params['field']}'.split('.').skip(1).join('.');
      setState(
        () => _jsonError = field.isEmpty
            ? texts.templateJsonWrong
            : texts.templateFieldsWrong(field),
      );
    }
  }

  void _handleType(StatementFileType type) {
    _newType = type;
    _tryAgain();
  }

  void _handleBalanceOff() => _change({
    for (final MapEntry(:key, :value) in _fields.entries)
      if (key != 'balance' && key != 'balanceLine') key: value,
  });

  Future<void> _handleSample() async {
    final StatementTemplateScreen(:data, :parser, :currency) = widget;
    final sample = await Navigator.of(context).push(
      MaterialPageRoute<StatementSample>(
        builder: (_) => StatementSampleScreen(
          data: data,
          parser: parser,
          currency: currency,
          onOpened: (context, sample) async =>
              Navigator.of(context).pop(sample),
        ),
      ),
    );
    if (sample == null || !mounted) return;

    setState(() {
      _sample = sample;
      _tried = null;
      _newType = null;
    });
    await _tryAgain();
  }

  Future<void> _handleDelete() async {
    final navigator = Navigator.of(context);
    final isDeleted = await navigator.push(
      MaterialPageRoute<bool>(
        builder: (context) => DeleteTemplateScreen(
          data: widget.data,
          id: widget.id!,
          name: _name(AppLocalizations.of(context)),
          text: AppLocalizations.of(context).statementTemplateDelete,
        ),
      ),
    );

    if (isDeleted == true && navigator.mounted) navigator.pop();
  }

  String _name(AppLocalizations texts) => widget.template == null
      ? texts.templateNew
      : statementTemplateName(widget.template!);

  Set<String> get _wrong => {
    if (widget.id == null && _fields['name'] == null) 'name',
    // Without it the amounts of another currency would be read as of this one.
    if (_hasCurrencies) 'currency',
    ...wrongFields(_fields),
  };

  bool get _isPdf => _fields['fileType'] == StatementFileType.pdf.name;

  Set<StatementPart> get _partsToFill {
    final wrong = _wrong;

    return {
      for (final part in StatementPart.values)
        if (part.fields.intersection(wrong).isNotEmpty) part,
      // A table without a header is known by the name of its file.
      if (wrong.contains('header') && !_isPdf) StatementPart.fileName,
      if (_isOtherType) StatementPart.type,
    };
  }

  /// Which of them belongs to the amount nobody has said yet.
  bool get _hasCurrencies =>
      (_tried?.trial?.hasCurrencies ?? false) && _fields['currency'] == null;

  bool get _isOtherType {
    final types = _tried?.trial?.types ?? const [];

    return types.isNotEmpty &&
        types.every((type) => type.name != _fields['fileType']);
  }

  /// Null when it can be saved.
  String? _missing(AppLocalizations texts) {
    if (_jsonError case final error?) return error;

    final wrong = _wrong;
    // Only a file tells it.
    final needsFile = wrong.remove('columnCount') && _sample == null;

    return wrong.isNotEmpty
        ? _missingFields(texts, wrong)
        : needsFile
        ? texts.statementFormSample
        : _isReading
        ? texts.sampleReading
        : _sample != null && !_isRead
        ? _nothingRead(texts)
        : null;
  }

  static const _mostNames = 3;

  /// In the order of the form.
  String _missingFields(AppLocalizations texts, Set<String> wrong) {
    final fields = {
      for (final part in StatementPart.values)
        ...part.fields.where(wrong.contains),
      ...wrong,
    };
    final names = fields
        .take(_mostNames)
        .map((field) => statementFieldName(texts, field, isPdf: _isPdf))
        .join(', ');

    return fields.length > _mostNames
        ? texts.statementFormFieldsMore(names, fields.length - _mostNames)
        : texts.statementFormFields(names);
  }

  String _nothingRead(AppLocalizations texts) {
    final unparsed = _tried?.trial?.statement?.unparsed ?? const [];

    return unparsed.isNotEmpty &&
            unparsed.every(
              (line) => line.reason == UnparsedReason.otherCurrency,
            )
        ? texts.statementFormOtherCurrency(_sample!.currency.code)
        : texts.statementFormNothing;
  }

  /// How much is read, seen wherever something is chosen.
  String? _count(AppLocalizations texts) =>
      switch (_isReading ? null : _tried?.trial?.statement) {
        null => null,
        ParsedStatement(:final lines, :final unparsed) =>
          texts.statementTrialCount(lines.length, unparsed.length),
      };

  bool get _isRead => switch (_tried?.trial?.statement) {
    null => false,
    final statement => statement.lines.isNotEmpty || statement.balance != null,
  };

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => _buildForm(
      context,
      isWide: columnsFor(constraints.maxWidth, textScaleOf(context), 2) > 1,
    ),
  );

  Widget _buildForm(BuildContext context, {required bool isWide}) {
    final texts = AppLocalizations.of(context);
    final StatementTemplateScreen(:data, :id) = widget;
    final missing = _missing(texts);
    final count = _count(texts);
    final template = missing == null ? statementTemplateOf(_fields) : null;
    final read = _buildRead();

    return CommandForm(
      data: data,
      command: template == null
          ? null
          : (commandId) =>
                SaveTemplate(commandId, templateId: id, template: template),
      missing: missing == null ? null : [?count, missing].join('\n'),
      note: count,
      isLong: true,
      side: isWide ? read : const [],
      send: (command) async => _savedId = await data.saveTemplate(
        command as SaveTemplate,
        // A file is not kept.
        const [],
      ),
      header: (_) => BackHeader(
        title: _name(texts),
        subtitle: texts.templateOfStatements,
        onBack: () => Navigator.of(context).maybePop(),
      ),
      label: texts.templateSave,
      runningLabel: texts.saving,
      unconfirmedText: id == null ? texts.splitUnconfirmed : null,
      unconfirmedLeave: (_) => LeaveFormScreen(
        warning: texts.templateLeave,
        text: texts.accountLeaveWarningText,
      ),
      leave: _isChanged
          ? (_) => LeaveFormScreen(
              warning: texts.templateNotSaved,
              text: texts.templateNotSavedText,
            )
          : null,
      finalRefusal: (error) => error.code == DomainErrorCode.notFound
          ? WarningBlock(tone: Tone.bad, title: texts.templateGone)
          : null,
      onDone: () => closeWith(context, texts.templateSaved, _savedId),
      builder: (_, _) => [
        if (_isText) ...[
          if (!isWide) ...read,
          ..._buildText(texts, template),
        ] else
          ..._buildFields(texts, template, isWide ? const [] : read),
        if (id != null)
          AtMost(
            width: AtMost.field,
            child: Builder(
              builder: (context) => TextButton(
                onPressed: Locked.of(context) ? null : _handleDelete,
                child: Text(texts.templateDelete),
              ),
            ),
          ),
      ],
    );
  }

  /// What the file gives, and where its columns are.
  List<Widget> _buildRead() {
    final sample = _sample;
    final trial = _tried?.trial;

    return [
      StatementTrialCard(
        trial: trial,
        failure: _tried?.failure,
        fileName: sample?.fileName,
        today: sample?.today,
        isReading: _isReading,
        columnsWere: widget.id == null ? null : widget.template!.columnCount,
        onAnother: _handleSample,
        onBalanceOff: _handleBalanceOff,
      ),
      if (!_isText)
        if ((sample, trial?.page)
            case (final sample?, (:final file, :final page, :final top))
            when _isPdf)
          PageColumns(
            page: (sample.unpacked.files[file] as PdfFile).pages[page],
            top: top,
            columns: trial!.columns,
            fields: _fields,
            onChanged: _change,
          ),
    ];
  }

  /// First what the user has to say, then what the file has said: the main
  /// columns, and the rest only when it is asked for.
  List<Widget> _buildFields(
    AppLocalizations texts,
    StatementTemplate? template,
    List<Widget> read,
  ) {
    final rest = [
      for (final part in StatementPart.values)
        if (!_asked.contains(part)) part,
    ];
    final main = rest.where(StatementPart.main.contains);
    final more = rest.where((part) => !StatementPart.main.contains(part));
    final wrong = _wrong;
    final isOpen =
        _hasMore ||
        more.any((part) => part.fields.intersection(wrong).isNotEmpty);

    return [
      if (_hasCurrencies)
        WarningBlock(
          tone: Tone.warn,
          title: texts.statementCurrencies,
          text: texts.statementCurrenciesText(_sample!.currency.code),
        ),
      AppCard(
        child: _buildParts([
          for (final part in StatementPart.values)
            if (_asked.contains(part)) part,
        ]),
      ),
      ...read,
      if (main.isNotEmpty) AppCard(child: _buildParts(main)),
      AppCard(
        hasRows: true,
        child: MergeSemantics(
          child: Semantics(
            expanded: isOpen,
            child: Control(
              onTap: () => setState(() => _hasMore = !isOpen),
              padding: const EdgeInsets.symmetric(
                horizontal: AppCard.rowPadding,
                vertical: 6,
              ),
              child: Row(
                spacing: AppSpace.inline,
                children: [
                  Expanded(
                    child: WholeWords(
                      texts.statementFormMore,
                      style: Theme.of(context).textTheme.titleMedium!,
                    ),
                  ),
                  Icon(
                    isOpen
                        ? Icons.expand_less_rounded
                        : Icons.expand_more_rounded,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      if (isOpen) ...[
        AppCard(child: _buildParts(more)),
        ..._buildText(texts, template),
      ],
    ];
  }

  Widget _buildParts(Iterable<StatementPart> parts) => StatementTemplateFields(
    parts: parts,
    input: _input,
    fields: _fields,
    wrong: _wrong,
    trial: _tried?.trial,
    sampleName: _sample?.fileName,
    isNameNeeded: widget.id == null,
    onName: _handleName,
    onType: _handleType,
    onChanged: _change,
  );

  /// The template as a text, on the screen or in a file.
  List<Widget> _buildText(
    AppLocalizations texts,
    StatementTemplate? template,
  ) => [
    Wrap(
      spacing: AppSpace.inline,
      children: [
        Chip(
          label: texts.templateForm,
          isSelected: !_isText,
          // It cannot show what is wrong in the text.
          onTap: _jsonError == null ? () => _handleTab(isText: false) : null,
        ),
        Chip(
          label: texts.templateText,
          isSelected: _isText,
          // A field that is not filled in has no text.
          onTap: _isText
              ? () {}
              : statementTemplateOf(_fields) == null
              ? null
              : () => _handleTab(isText: true),
        ),
      ],
    ),
    if (_jsonError != null) Text(texts.templateTextFirst),
    if (_isText)
      AppCard(
        child: LabeledField(
          label: texts.templateJson,
          controller: _json,
          hint: texts.statementJsonHint,
          error: _jsonError,
          maxLines: 12,
          isVerbatim: true,
          keyboardType: TextInputType.multiline,
          onChanged: _handleJson,
        ),
      ),
    AtMost(
      width: AtMost.field,
      child: Builder(
        builder: (context) => TextButton(
          onPressed: template == null || Locked.of(context)
              ? null
              : () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => ExportScreen(template: template),
                  ),
                ),
          child: Text(texts.templateExport),
        ),
      ),
    ),
  ];

  /// Something would be lost without a question.
  bool get _isChanged =>
      _jsonError != null ||
      (widget.id == null
          ? jsonEncode(_fields) != jsonEncode(_firstFields)
          : jsonEncode(statementTemplateOf(_fields)?.toJson()) !=
                jsonEncode(widget.template!.toJson()));
}
