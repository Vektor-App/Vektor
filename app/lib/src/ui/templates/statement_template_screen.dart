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
import '../chip.dart';
import '../command_form.dart';
import '../done_message.dart';
import '../import/statement_text.dart';
import '../labeled_field.dart';
import '../leave_form_screen.dart';
import '../screen_layout.dart';
import '../theme.dart';
import '../tone.dart';
import '../warning_block.dart';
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

  /// Null when it can be saved.
  String? _missing(AppLocalizations texts) {
    if (_jsonError case final error?) return error;

    final wrong = wrongFields(_fields);
    if (widget.id == null && _fields['name'] == null) wrong.add('name');
    // Only a file tells it.
    final needsFile = wrong.remove('columnCount') && _sample == null;

    return wrong.isNotEmpty
        ? texts.statementFormMissing
        : needsFile
        ? texts.statementFormSample
        : _isReading
        ? texts.sampleReading
        : _sample != null && !_isRead
        ? texts.statementFormNothing
        : null;
  }

  bool get _isRead => switch (_tried?.trial?.statement) {
    null => false,
    final statement => statement.lines.isNotEmpty || statement.balance != null,
  };

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final StatementTemplateScreen(:data, :id) = widget;
    final sample = _sample;
    final trial = _tried?.trial;
    final missing = _missing(texts);
    final template = missing == null ? statementTemplateOf(_fields) : null;

    return CommandForm(
      data: data,
      command: template == null
          ? null
          : (commandId) =>
                SaveTemplate(commandId, templateId: id, template: template),
      missing: missing,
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
      secondary: ({required mayBeApplied}) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextButton(
            onPressed: mayBeApplied || template == null
                ? null
                : () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => ExportScreen(template: template),
                    ),
                  ),
            child: Text(texts.templateExport),
          ),
          if (id != null)
            TextButton(
              onPressed: mayBeApplied ? null : _handleDelete,
              child: Text(texts.templateDelete),
            ),
        ],
      ),
      builder: (_, _) => [
        Wrap(
          spacing: AppSpace.inline,
          children: [
            Chip(
              label: texts.templateForm,
              isSelected: !_isText,
              // It cannot show what is wrong in the text.
              onTap: _jsonError == null
                  ? () => _handleTab(isText: false)
                  : null,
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
        StatementTrialCard(
          trial: trial,
          failure: _tried?.failure,
          fileName: sample?.fileName,
          today: sample?.today,
          isReading: _isReading,
          columnsWere: id == null ? null : widget.template!.columnCount,
          onAnother: _handleSample,
          onBalanceOff: _handleBalanceOff,
        ),
        if (!_isText)
          if ((sample, trial?.page)
              case (final sample?, (:final file, :final page, :final top))
              when _fields['fileType'] == StatementFileType.pdf.name)
            PageColumns(
              page: (sample.unpacked.files[file] as PdfFile).pages[page],
              top: top,
              columns: trial!.columns,
              fields: _fields,
              onChanged: _change,
            ),
        if (!_isText)
          StatementTemplateFields(
            input: _input,
            fields: _fields,
            trial: trial,
            sampleName: sample?.fileName,
            isNameNeeded: id == null,
            onName: _handleName,
            onType: _handleType,
            onChanged: _change,
          ),
      ],
    );
  }

  /// Something would be lost without a question.
  bool get _isChanged =>
      widget.id == null ||
      _jsonError != null ||
      jsonEncode(statementTemplateOf(_fields)?.toJson()) !=
          jsonEncode(widget.template!.toJson());
}
