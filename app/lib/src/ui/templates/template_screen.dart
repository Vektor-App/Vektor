import 'dart:convert';

import 'package:material_ui/material_ui.dart' hide Chip;
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../capture/notification_channel.dart';
import '../../capture/notification_ingest.dart';
import '../../local/user_data.dart';
import '../../parse/own_words.dart';
import '../../parse/template_preview.dart';
import '../app_card.dart';
import '../app_scope.dart';
import '../card_columns.dart';
import '../chip.dart';
import '../command_form.dart';
import '../done_message.dart';
import '../labeled_field.dart';
import '../leave_form_screen.dart';
import '../screen_layout.dart';
import '../seen_whole.dart';
import '../theme.dart';
import '../tone.dart';
import '../warning_block.dart';
import 'delete_template_screen.dart';
import 'export_screen.dart';
import 'rerun_screen.dart';
import 'sample_card.dart';
import 'sample_screen.dart';
import 'saved_notifications.dart';
import 'shop_mark_screen.dart';
import 'template_fields.dart';
import 'tried_sample.dart';
import 'unread_screen.dart';
import 'word_screen.dart';

/// A template for notifications: what it makes of the samples, its fields, and
/// the same as text (UC-17).
class TemplateScreen extends StatefulWidget {
  const TemplateScreen({
    required this.data,
    required this.currency,
    required this.template,
    required this.samples,
    required this.tried,
    required this.onRerun,
    required this.onAccount,
    this.onReview,
    this.id,
    this.appLabel,
    this.device,
    super.key,
  });

  final UserData data;

  /// Of the accounts.
  final Currency currency;
  final NotificationTemplate template;
  final Future<List<String>> samples;

  /// The [samples] with the [template].
  final Future<List<TriedSample>> tried;

  /// See [NotificationIngest.rerun].
  final Future<RerunReport> Function(NotificationTemplate template) onRerun;

  /// Lets the user choose the account of the app `package`. True: it is chosen.
  final Future<bool> Function(BuildContext context, String package) onAccount;

  /// Opens the "review" queue. Null: it is under this screen.
  final VoidCallback? onReview;

  /// Null for a new one.
  final String? id;

  /// Of its app, when a device of the user reads it.
  final String? appLabel;

  /// This one, for the text of a notification that it did not recognize: it reads
  /// the app with the template once that is saved, and the text at once.
  final DeviceId? device;

  @override
  State<TemplateScreen> createState() => _TemplateScreenState();
}

class _TemplateScreenState extends State<TemplateScreen> {
  /// Null until it is saved.
  late var _id = widget.id;

  /// The last try has got so far that the template is on the server.
  var _isStored = false;

  /// As it is on the server.
  late var _saved = widget.template;
  late var _template = widget.template;
  late var _samples = widget.samples;
  late var _tried = widget.tried;
  late final _input = TemplateInput(_template);
  final _json = TextEditingController();
  var _isText = false;

  /// The one that was chosen here.
  AppInfo? _app;

  /// One that is not saved yet.
  var _isSampleAdded = false;

  /// The words that the user has called names, in small letters.
  final _names = <String>{};

  /// What is wrong in the text. Then [_template] is the last right one.
  String? _jsonError;

  @override
  void dispose() {
    _input.dispose();
    _json.dispose();
    super.dispose();
  }

  void _change(NotificationTemplate template) => setState(() {
    _template = template;
    _tryAgain();
  });

  /// Outside of the fields, so what they show changes too.
  void _handleExplained(NotificationTemplate? template) {
    if (template == null || !mounted) return;

    _change(template);
    _show();
  }

  void _show() {
    _input.show(_template);
    _json.text = const JsonEncoder.withIndent('  ').convert(_template);
    _jsonError = null;
  }

  void _tryAgain() => _tried = trySamples(
    AppScope.of(context).parser,
    _template,
    _samples,
    widget.currency,
  );

  Future<bool> _handleConfirm() async {
    final unread = [
      for (final sample in await _tried)
        if (sample.preview.isUnread) sample.preview.text,
    ];
    if (unread.isEmpty) return true;
    if (!mounted) return false;

    final isSaved = await Navigator.of(context).push(
      MaterialPageRoute<bool>(builder: (_) => UnreadScreen(samples: unread)),
    );
    if (isSaved == true) return true;

    // Why the first sample is not recognized.
    if (mounted) SeenWhole.showMessage(context.findRenderObject()!);

    return false;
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
      if (template is! NotificationTemplate) {
        throw const JsonPlace('template.kind').invalid();
      }

      _jsonError = null;
      _change(template);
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

  Future<void> _handleWord(TriedSample sample, String word) async {
    // The next answer is on its way.
    if (sample.template != _template) return;

    _handleExplained(
      await Navigator.of(context).push(
        MaterialPageRoute<NotificationTemplate>(
          builder: (_) => WordScreen(
            word: word,
            template: _template,
            isSignMissing: sample.preview.reason == UnreadReason.noSign,
            shop: sample.preview.shop,
            onName: () => setState(() => _names.add(word.toLowerCase())),
          ),
        ),
      ),
    );
  }

  Future<void> _handleShop(TriedSample sample, ShopMark mark) async {
    if (sample.template != _template) return;

    _handleExplained(
      await Navigator.of(context).push(
        MaterialPageRoute<NotificationTemplate>(
          builder: (_) => ShopMarkScreen(mark: mark),
        ),
      ),
    );
  }

  void _setSamples(List<String> Function(List<String> samples) change) =>
      setState(() {
        _samples = _samples.then(change);
        _tryAgain();
      });

  Future<void> _handleAnother(List<String> taken) async {
    final texts = AppLocalizations.of(context);
    final saved = savedTexts(widget.data, package: _template.package);
    final sample = await Navigator.of(context).push(
      MaterialPageRoute<String>(
        builder: (_) => SampleScreen(
          title: texts.sampleAnother,
          text: texts.sampleAnotherText,
          taken: taken,
          saved: saved,
          onUse: (context, sample, _) async =>
              Navigator.of(context).pop(sample),
        ),
      ),
    );

    if (sample != null && mounted) {
      _isSampleAdded = true;
      _setSamples((samples) => [...samples, sample]);
    }
  }

  /// It can be a private text, so it does not wait until the template is saved.
  Future<void> _handleRemoveSample(String sample) async {
    _setSamples(
      (samples) => [
        for (final text in samples)
          if (text != sample) text,
      ],
    );

    if (_id case final id?) await widget.data.removeSample(id, sample);
  }

  /// When a later step fails, the next try saves the same template again.
  Future<void> _handleSend(Command command) async {
    final TemplateScreen(:data, :device) = widget;
    final SaveTemplate(:template) = command as SaveTemplate;
    _isStored = false;
    final id = await data.saveTemplate(command, await _samples);
    _isStored = true;
    if (mounted) setState(() => _id = id);

    if (device != null && template is NotificationTemplate) {
      await data.useTemplate(id, package: template.package, device: device);
    }
  }

  /// The template is saved.
  Future<void> _handleRerun() async {
    final navigator = Navigator.of(context);
    final template = _saved = _template;
    _isSampleAdded = false;
    // It can fail before the screen listens.
    final report = widget.onRerun(template)..ignore();
    final isDone = await navigator.push(
      MaterialPageRoute<bool>(
        builder: (_) => RerunScreen(
          name: _name,
          report: report,
          onRepeat: () => widget.onRerun(template),
          onAccount: () => widget.onAccount(context, template.package),
          onReview: widget.onReview,
        ),
      ),
    );

    if (isDone == true && mounted) navigator.pop();
  }

  Future<void> _handleDelete() async {
    final navigator = Navigator.of(context);
    final isDeleted = await navigator.push(
      MaterialPageRoute<bool>(
        builder: (_) =>
            DeleteTemplateScreen(data: widget.data, id: _id!, name: _name),
      ),
    );

    if (isDeleted == true && navigator.mounted) navigator.pop();
  }

  void _handleApp(AppInfo app) {
    _app = app;
    _change(copyTemplate(_template, {'package': app.package}));
  }

  String? get _appLabel {
    final package = _template.package;

    return package == _app?.package
        ? _app!.appLabel
        : package == widget.template.package
        ? widget.appLabel
        : null;
  }

  /// Something would be lost without a question.
  bool get _isChanged =>
      _id == null ||
      _isSampleAdded ||
      _jsonError != null ||
      jsonEncode(_template) != jsonEncode(_saved);

  String get _name => _appLabel ?? _template.package;

  /// Null when it can be saved.
  String? _missing(AppLocalizations texts) {
    if (_jsonError case final error?) return error;

    final wrong = [
      for (final error in TemplateValidator.validate(_template)) error.field,
    ];

    return wrong.isEmpty
        ? null
        : wrong.contains('package')
        ? texts.templateAppMissing
        : texts.templateFieldsWrong(wrong.join(', '));
  }

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _tried,
    builder: (context, snapshot) => _buildForm(context, snapshot.data),
  );

  /// The samples are [tried] with the template. Null until the first answer.
  Widget _buildForm(BuildContext context, List<TriedSample>? tried) {
    final texts = AppLocalizations.of(context);
    final TemplateScreen(:data, :currency, :device) = widget;
    final id = _id;
    final template = _template;
    final missing = _missing(texts);

    return CommandForm(
      data: data,
      command: missing == null
          ? (commandId) =>
                SaveTemplate(commandId, templateId: id, template: template)
          : null,
      missing: missing,
      confirm: _handleConfirm,
      send: _handleSend,
      header: (_) => BackHeader(
        title: id == null ? texts.templateNew : _name,
        subtitle: texts.templateOf,
        onBack: () => Navigator.of(context).maybePop(),
      ),
      label: device == null ? texts.templateSave : texts.unrecognizedRun,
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
      finalRefusal: (error) =>
          error.code == DomainErrorCode.notFound && !_isStored
          ? WarningBlock(tone: Tone.bad, title: texts.templateGone)
          : null,
      onDone: device == null
          ? () => closeWith(context, texts.templateSaved)
          : _handleRerun,
      others: [
        if (device == null && id != null && missing == null)
          (
            label: texts.templateRerun,
            command: (commandId) =>
                SaveTemplate(commandId, templateId: id, template: template),
            isFilled: true,
          ),
      ],
      onOtherDone: _handleRerun,
      secondary: ({required mayBeApplied}) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextButton(
            onPressed: mayBeApplied || missing != null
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
        CardGroup(
          children: [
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
                  onTap: _isText ? () {} : () => _handleTab(isText: true),
                ),
              ],
            ),
            if (_jsonError != null) Text(texts.templateTextFirst),
            if (_isText)
              AppCard(
                child: LabeledField(
                  label: texts.templateJson,
                  controller: _json,
                  hint: texts.templateJsonHint,
                  error: _jsonError,
                  maxLines: 12,
                  isVerbatim: true,
                  keyboardType: TextInputType.multiline,
                  onChanged: _handleJson,
                ),
              ),
            _buildSamples(tried),
          ],
        ),
        if (!_isText)
          TemplateFields(
            input: _input,
            template: template,
            appLabel: _appLabel,
            words: [
              for (final word in OwnWords.of(template))
                if (!(tried ?? const []).any(
                  (sample) =>
                      OwnWords.inText(template, sample.text).contains(word),
                ))
                  word,
            ],
            onApp: _handleApp,
            onChanged: _change,
          ),
      ],
    );
  }

  /// Null until the first answer.
  Widget _buildSamples(List<TriedSample>? tried) {
    final texts = AppLocalizations.of(context);
    final samples = [
      for (final sample in tried ?? const <TriedSample>[]) sample.text,
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpace.betweenCards,
      children: [
        Semantics(
          header: true,
          child: Padding(
            padding: const EdgeInsets.only(left: 10),
            child: Text(
              texts.templateRecognized,
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
        ),
        if (tried == null) AppCard(child: Text(texts.sampleReading)),
        for (final sample in tried ?? const <TriedSample>[])
          SampleCard(
            sample: sample,
            currency: widget.currency,
            words: OwnWords.inText(_template, sample.text),
            names: _names,
            onRemoveWord: _jsonError == null
                ? (word) => _handleExplained(OwnWords.remove(_template, word))
                : null,
            // It would take the place of what is typed.
            onWord: _jsonError == null
                ? (word) => _handleWord(sample, word)
                : null,
            onShop: _jsonError == null
                ? (mark) => _handleShop(sample, mark)
                : null,
            onRemove: samples.length == 1
                ? null
                : () => _handleRemoveSample(sample.text),
          ),
        if (tried != null)
          SecondaryButton(
            label: tried.isEmpty ? texts.sampleTitle : texts.sampleAnother,
            onPressed: () => _handleAnother(samples),
          ),
      ],
    );
  }
}
