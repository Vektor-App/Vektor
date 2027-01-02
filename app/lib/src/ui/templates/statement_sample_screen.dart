import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../import/container_unpacker.dart';
import '../../import/file_access.dart';
import '../../import/pdf_reader.dart';
import '../../import/statement_import.dart';
import '../../import/unpack_task.dart';
import '../../local/time_zone.dart';
import '../../local/user_data.dart';
import '../../parse/parse_runner.dart';
import '../../parse/statement_text.dart';
import '../app_card.dart';
import '../app_scope.dart';
import '../import/statement_text.dart';
import '../labeled_field.dart';
import '../screen_layout.dart';
import '../theme.dart';
import '../tone.dart';
import '../warning_block.dart';

/// There is no text in the files, as in a scan.
class NoStatementText implements Exception {
  const NoStatementText();
}

/// Opens a statement to make a template with, on the device. [onOpened] gets
/// what is in it, and throws [NoStatementText] when nothing can be read there.
class StatementSampleScreen extends StatefulWidget {
  const StatementSampleScreen({
    required this.data,
    required this.parser,
    required this.currency,
    required this.onOpened,
    super.key,
  });

  final UserData data;
  final ParseRunner parser;

  /// Of the accounts.
  final Currency currency;
  final Future<void> Function(BuildContext context, StatementSample sample)
  onOpened;

  @override
  State<StatementSampleScreen> createState() => _StatementSampleScreenState();
}

class _StatementSampleScreenState extends State<StatementSampleScreen> {
  final _password = TextEditingController();

  /// Of the file that needs a password: it can be read only once.
  Uint8List? _bytes;
  var _fileName = '';
  var _hadPassword = false;

  /// The last one.
  Future<void>? _action;

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  void _run(Future<void> action) {
    action.ignore();
    setState(() {
      _action = action;
    });
  }

  Future<void> _handleChoose() async {
    final files = AppScope.of(context).files;
    final PickedFile? file;

    try {
      file = await files.pick(statementExtensions);
    } on Exception {
      if (mounted) {
        _run(Future.error(const Unreadable(UnreadableReason.failed)));
      }
      return;
    }

    if (file == null) return;
    if (!mounted) return file.discard();

    _password.clear();
    _hadPassword = false;
    _fileName = oneLine(file.name);
    _bytes = null;
    _run(_readFile(file));
  }

  Future<void> _readFile(PickedFile file) async {
    try {
      _bytes = await file.read(maxBytes: maxStatementBytes);
    } on FileTooLarge {
      rethrow;
    } on Exception {
      throw const Unreadable(UnreadableReason.failed);
    }

    await _open(null);
  }

  void _handlePassword() {
    final password = _password.text;
    if (password.isEmpty) return;

    _password.clear();
    _hadPassword = true;
    _run(_open(password));
  }

  Future<void> _open(String? password) async {
    final StatementSampleScreen(:data, :parser, :currency, :onOpened) = widget;
    final unpacked = await ContainerUnpacker(parser)
        .unpack(_bytes!, password: password);
    // After the end of the session the database is closed.
    if (!mounted) return;

    final today = dayOf(inTimeZone(data.now(), await data.timeZone()));
    if (!mounted) return;

    await onOpened(context, (
      fileName: _fileName,
      unpacked: unpacked,
      currency: currency,
      today: today,
    ));
  }

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _action,
    builder: (context, action) => _buildState(
      context,
      isRunning: action.connectionState == ConnectionState.waiting,
      error: action.connectionState == ConnectionState.done
          ? action.error
          : null,
    ),
  );

  Widget _buildState(
    BuildContext context, {
    required bool isRunning,
    required Object? error,
  }) {
    final texts = AppLocalizations.of(context);
    final needsPassword = error is WrongPassword;
    final refusal = switch (error) {
      null || WrongPassword() => null,
      FileTooLarge() => texts.statementTooLarge,
      NoStatementText() => texts.statementSampleNoText,
      Unreadable(:final reason) => unreadableText(texts, reason),
      _ => unreadableText(texts, UnreadableReason.failed),
    };

    return ScreenLayout(
      isForm: true,
      header: BackHeader(
        title: texts.statementSampleTitle,
        subtitle: _fileName.isEmpty ? null : _fileName,
      ),
      actions: [
        if (needsPassword)
          ListenableBuilder(
            listenable: _password,
            builder: (_, _) => MainButton(
              label: texts.statementPasswordOpen,
              onPressed: _password.text.isEmpty ? null : _handlePassword,
            ),
          )
        else
          MainButton(
            label: isRunning
                ? texts.statementReading
                : refusal == null
                ? texts.statementChooseFile
                : texts.templateImportAgain,
            onPressed: isRunning ? null : _handleChoose,
          ),
        if (needsPassword)
          SecondaryButton(
            label: texts.templateImportAgain,
            onPressed: _handleChoose,
          ),
      ],
      children: [
        if (refusal != null)
          Semantics(
            liveRegion: true,
            child: WarningBlock(
              tone: Tone.bad,
              title: refusal,
              text: error is NoStatementText
                  ? texts.statementSampleNoTextHint
                  : null,
            ),
          ),
        AppCard(
          child: needsPassword
              ? LabeledField(
                  label: texts.statementPassword,
                  controller: _password,
                  hint: texts.statementPasswordHint,
                  error: _hadPassword ? texts.statementPasswordWrong : null,
                  obscureText: true,
                  isVerbatim: true,
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _handlePassword(),
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: AppSpace.betweenCards,
                  children: [
                    Text(texts.statementSampleText),
                    Text(
                      texts.statementFormats,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
        ),
        WarningBlock(
          tone: Tone.info,
          title: texts.statementPrivacy,
          text: texts.statementSamplePrivate,
        ),
      ],
    );
  }
}
