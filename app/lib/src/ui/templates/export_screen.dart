import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../parse/own_words.dart';
import '../app_card.dart';
import '../app_scope.dart';
import '../done_message.dart';
import '../screen_layout.dart';
import '../theme.dart';
import '../tone.dart';
import '../warning_block.dart';

/// Shows all that goes into the file before the user saves it (T-I5).
class ExportScreen extends StatefulWidget {
  const ExportScreen({required this.template, super.key});

  final Template template;

  @override
  State<ExportScreen> createState() => _ExportScreenState();
}

class _ExportScreenState extends State<ExportScreen> {
  var _isRunning = false;
  var _hasFailed = false;

  String get _fileName => switch (widget.template) {
    NotificationTemplate(:final package) => '$package.json',
    StatementTemplate() => 'statement-template.json',
  };

  Future<void> _handleSave(String content) async {
    final texts = AppLocalizations.of(context);
    final files = AppScope.of(context).files;
    setState(() {
      _isRunning = true;
      _hasFailed = false;
    });

    var isSaved = false;
    var hasFailed = false;
    try {
      isSaved = await files.save(_fileName, Stream.value(utf8.encode(content)));
    } on Exception {
      hasFailed = true;
    }
    if (!mounted) return;

    if (isSaved) return closeWith(context, texts.templateExported);

    setState(() {
      _isRunning = false;
      _hasFailed = hasFailed;
    });
  }

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final template = widget.template;
    final portable = template is NotificationTemplate
        ? OwnWords.without(template)
        : template;

    if ((portable, template)
        case (
          final NotificationTemplate portable,
          final NotificationTemplate template,
        )
        when OwnWords.leftIn(portable, of: template) != null) {
      return ScreenLayout(
        header: BackHeader(title: texts.templateExport),
        children: [
          WarningBlock(
            tone: Tone.warn,
            title: texts.templateNotPortable,
            text: texts.templateNotPortableText(
              OwnWords.leftIn(portable, of: template)!,
            ),
          ),
        ],
      );
    }

    final content = TemplateExport.toPortable(portable);

    return ScreenLayout(
      header: BackHeader(title: texts.templateExport, subtitle: _fileName),
      actions: [
        MainButton(
          label: texts.templateExportSave,
          onPressed: _isRunning ? null : () => _handleSave(content),
        ),
      ],
      children: [
        if (_hasFailed)
          WarningBlock(
            tone: Tone.bad,
            title: texts.templateNotExported,
            text: texts.templateNotExportedText,
          ),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpace.betweenCards,
            children: [
              Text(
                template is StatementTemplate
                    ? texts.statementExportText
                    : texts.templateExportText,
              ),
              Text(content, style: Theme.of(context).textTheme.bodySmall),
            ],
          ),
        ),
      ],
    );
  }
}
