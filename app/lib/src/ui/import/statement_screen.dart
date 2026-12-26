import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../import/file_access.dart';
import '../../import/pdf_reader.dart';
import '../../import/statement_import.dart';
import '../../local/account.dart';
import '../../local/auth.dart';
import '../../local/template_row.dart';
import '../../local/time_zone.dart';
import '../../parse/parse_runner.dart';
import '../app_card.dart';
import '../app_scope.dart';
import '../choice_screen.dart';
import '../command_form.dart';
import '../day_text.dart';
import '../entry.dart';
import '../labeled_field.dart';
import '../leave_form_screen.dart';
import '../refusal_block.dart';
import '../screen_layout.dart';
import '../templates/statement_sample_screen.dart';
import '../templates/statement_template_screen.dart';
import '../theme.dart';
import '../tone.dart';
import '../warning_block.dart';
import '../whole_words.dart';
import 'statement_choice.dart';
import 'statement_done.dart';
import 'statement_file_card.dart';
import 'statement_preview_view.dart';
import 'statement_text.dart';

/// Imports a statement of a bank (UC-16): the file, what is in it, and what has
/// become of it. All of it is one screen, "back" goes to the choice of a file.
class StatementScreen extends StatefulWidget {
  const StatementScreen({
    required this.session,
    required this.parser,
    required this.timeZone,
    required this.usualAccount,
    required this.onReview,
    required this.onFeed,
    super.key,
  });

  final Session session;
  final ParseRunner parser;

  /// Of the user.
  final String timeZone;

  /// The one to start with.
  final Future<Account?> usualAccount;

  /// Opens the "review" queue.
  final VoidCallback onReview;
  final VoidCallback onFeed;

  @override
  State<StatementScreen> createState() => _StatementScreenState();
}

class _StatementScreenState extends State<StatementScreen> {
  late final _import = StatementImport(widget.session, widget.parser);
  final _password = TextEditingController();
  String? _accountId;

  /// The last one. An earlier one, such as the reading of a file that is not
  /// wanted any more, is not looked at.
  Future<void>? _action;

  /// The answer to the import is not here, or it was lost.
  var _mayBeImported = false;

  @override
  void dispose() {
    // Also when the session ends: nothing of the file stays or is sent then.
    _import.clear();
    _password.dispose();
    super.dispose();
  }

  void _run(Future<void> action) {
    action.ignore();
    setState(() {
      _action = action;
    });
  }

  void _forget() {
    _import.clear();
    _password.clear();
    setState(() {
      _action = null;
      _mayBeImported = false;
    });
  }

  Future<void> _handleChoose(String accountId) async {
    final files = AppScope.of(context).files;
    final PickedFile? file;

    try {
      file = await files.pick(statementExtensions);
    } on Exception {
      if (mounted) {
        _run(
          Future.error(
            const DomainError(DomainErrorCode.couldNotReadFile, {
              'reason': 'failed',
            }),
          ),
        );
      }
      return;
    }

    if (file == null) return;
    if (!mounted) return file.discard();

    _password.clear();
    _run(_read(_import.preview(file, accountId: accountId)));
  }

  void _handlePassword() {
    final password = _password.text;
    if (password.isEmpty) return;

    _password.clear();
    _run(_read(_import.retry(password: password)));
  }

  /// Who has no template for statements yet comes to the form at once.
  Future<void> _read(Future<void> reading) async {
    await reading;
    final state = _import.state.value;
    if (!mounted || state is! TemplateNeeded) return;

    final data = widget.session.data;
    if (!data.isLoaded || (await data.statementTemplates.first).isNotEmpty) {
      return;
    }
    if (mounted && _import.state.value == state) await _makeTemplate();
  }

  /// Tries the [saved] template on the file, or what the file says itself, and
  /// opens the form.
  Future<void> _makeTemplate([SavedStatementTemplate? saved]) async {
    final sample = _import.sample;
    if (sample == null) return;

    final tried = await tryStatement(
      widget.parser,
      sample,
      fields: saved?.template.toJson()?..remove('name'),
    );
    if (!mounted || _import.sample != sample) return;

    if (saved == null && tried.trial == null) {
      throw switch (tried.failure) {
        null => const NoStatementText(),
        final reason => DomainError(DomainErrorCode.couldNotReadFile, {
          'reason': reason.name,
        }),
      };
    }

    unawaited(_openForm(sample, tried, saved));
  }

  /// The file is read again with the template that was saved.
  Future<void> _openForm(
    StatementSample sample,
    TriedStatement tried,
    SavedStatementTemplate? saved,
  ) async {
    final id = await Navigator.of(context).push(
      MaterialPageRoute<String>(
        builder: (_) => StatementTemplateScreen(
          data: widget.session.data,
          parser: widget.parser,
          currency: sample.currency,
          id: saved?.id,
          template: saved?.template,
          sample: sample,
          tried: tried,
        ),
      ),
    );

    if (id != null && mounted) _run(_import.retry(templateId: id));
  }

  void _handleImport(StatementPreview preview) => _run(_confirm(preview));

  Future<void> _confirm(StatementPreview preview) async {
    final wasLost = _mayBeImported;
    _mayBeImported = true;

    try {
      await _import.confirm(preview);
      _mayBeImported = false;
    } on DomainError catch (error) {
      if (error.code != DomainErrorCode.serverUnavailable) {
        _mayBeImported = wasLost && undecidedCodes.contains(error.code);
      }
      rethrow;
    }
  }

  Future<void> _handleBack() async {
    if (_mayBeImported) {
      final texts = AppLocalizations.of(context);
      final leaves = await Navigator.of(context).push(
        MaterialPageRoute<bool>(
          builder: (_) => LeaveFormScreen(
            title: texts.statementLeaveTitle,
            warning: texts.statementLeave,
            text: texts.statementLeaveText,
          ),
        ),
      );

      // The answer can come meanwhile.
      if (!mounted || leaves != true || !_mayBeImported) return;
    }

    _forget();
  }

  Future<void> _handleAccount(List<Account> accounts, String? selected) async {
    final names = {for (final account in accounts) account.id: account.name};
    final chosen = await Navigator.of(context).push(
      MaterialPageRoute<String>(
        builder: (context) => ChoiceScreen(
          title: AppLocalizations.of(context).statementAccount,
          values: [...names.keys],
          selected: selected,
          labelOf: (id) => names[id]!,
        ),
      ),
    );

    if (chosen != null && mounted) setState(() => _accountId = chosen);
  }

  /// Closes everything above the main screen first.
  void _handleOpen(VoidCallback onOpen) {
    Navigator.of(context).popUntil((route) => route.isFirst);
    onOpen();
  }

  @override
  Widget build(BuildContext context) {
    final data = widget.session.data;

    return StreamBuilder(
      stream: data.allAccounts,
      builder: (_, accounts) => StreamBuilder(
        stream: data.statementTemplates,
        builder: (_, templates) => StreamBuilder(
          stream: data.balances,
          builder: (_, balances) => StreamBuilder(
            stream: data.engine.status,
            builder: (_, status) => ValueListenableBuilder(
              valueListenable: _import.state,
              builder: (_, state, _) => FutureBuilder(
                future: _action,
                builder: (context, action) => PopScope(
                  canPop: state is NoStatement || state is StatementImported,
                  onPopInvokedWithResult: (didPop, _) {
                    if (!didPop) _handleBack();
                  },
                  child: _buildState(
                    context,
                    state,
                    accounts: accounts.data,
                    // After an update of the app they come with the next sync.
                    templates:
                        data.isLoaded || (templates.data ?? []).isNotEmpty
                        ? templates.data
                        : null,
                    balances: balances.data ?? const {},
                    isOffline: status.data?.online == false,
                    isRunning:
                        action.connectionState == ConnectionState.waiting,
                    error: switch (action.error) {
                      final DomainError error
                          when action.connectionState == ConnectionState.done =>
                        error,
                      _ => null,
                    },
                    hasNoText: action.error is NoStatementText,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// The [accounts] and the [templates] are null until they are read.
  Widget _buildState(
    BuildContext context,
    ImportState state, {
    required List<Account>? accounts,
    required List<SavedStatementTemplate>? templates,
    required Map<String, BalanceView> balances,
    required bool isOffline,
    required bool isRunning,
    required DomainError? error,
    required bool hasNoText,
  }) {
    if (state is! ChosenStatement) {
      final active = accounts?.where((account) => !account.isArchived).toList();

      return StatementChoice(
        data: widget.session.data,
        timeZone: widget.timeZone,
        accounts: active,
        usualAccount: widget.usualAccount,
        accountId: _accountId,
        refusal: _refusal(
          AppLocalizations.of(context),
          error,
          isOffline: isOffline,
        ),
        isOffline: isOffline,
        onAccount: (selected) => _handleAccount(active!, selected),
        onChoose: _handleChoose,
      );
    }

    final texts = AppLocalizations.of(context);
    final today = dayOf(inTimeZone(widget.session.data.now(), widget.timeZone));
    final accountName = accounts
        ?.where((account) => account.id == state.file.accountId)
        .firstOrNull
        ?.name;
    final onAnother = isRunning && state is! ReadingStatement
        ? null
        : () => _handleChoose(state.file.accountId);
    // Nothing here needs the connection, only the account can be gone.
    final refusal = _refusal(texts, error, isOffline: false);
    final another = MainButton(
      label: texts.templateImportAgain,
      onPressed: onAnother,
    );
    final create = MainButton(
      label: isRunning ? texts.statementReading : texts.statementCreateTemplate,
      onPressed: isRunning ? null : () => _run(_makeTemplate()),
    );
    Widget screen(List<Widget> children, List<Widget> actions) => ScreenLayout(
      header: BackHeader(title: texts.statementTitle, onBack: _handleBack),
      actions: actions,
      children: [
        StatementFileCard(
          file: state.file,
          accountName: accountName,
          onChange: onAnother,
        ),
        ...children,
      ],
    );
    Widget already(DateTime day) => Semantics(
      liveRegion: true,
      child: WarningBlock(
        tone: Tone.info,
        icon: Icons.copy_rounded,
        title: texts.statementAlready(
          dayText(context, dayOf(day), today: today),
        ),
        text: texts.statementAlreadyText,
      ),
    );

    switch (state) {
      case ReadingStatement():
        return screen(
          [const _Reading()],
          [
            TextButton(
              onPressed: _handleBack,
              child: Text(texts.statementCancel),
            ),
          ],
        );
      case PasswordNeeded(:final isWrong):
        return screen(
          [?refusal, _buildPassword(texts, isWrong: isWrong)],
          [
            ListenableBuilder(
              listenable: _password,
              builder: (_, _) => MainButton(
                label: texts.statementPasswordOpen,
                onPressed: _password.text.isEmpty ? null : _handlePassword,
              ),
            ),
          ],
        );
      // No template can read it.
      case TemplateNeeded() when hasNoText:
        return screen(
          [
            WarningBlock(
              tone: Tone.bad,
              title: texts.statementSampleNoText,
              text: texts.statementSampleNoTextHint,
            ),
          ],
          [another],
        );
      case TemplateNeeded():
        return screen(
          [
            ?refusal,
            WarningBlock(
              tone: Tone.warn,
              title: texts.statementNoTemplate,
              text: switch (templates) {
                null => null,
                [] => texts.statementNoTemplates,
                _ => texts.statementNoTemplateText,
              },
            ),
            if (templates != null && templates.isNotEmpty)
              _buildTemplates(templates),
          ],
          [create],
        );
      case StatementRefused(:final error, :final templateId):
        final saved = templates
            ?.where((saved) => saved.id == templateId)
            .firstOrNull;
        final reason = unreadableReason(error);
        final isAgain =
            reason == UnreadableReason.failed ||
            reason == UnreadableReason.timeout;

        return screen(
          [
            ?refusal,
            Semantics(
              liveRegion: true,
              child: WarningBlock(
                tone: Tone.bad,
                title: refusedFileText(texts, error),
                text: texts.statementNothing,
              ),
            ),
            if (reason == UnreadableReason.wrongTemplate && templates != null)
              _buildTemplates(templates),
          ],
          [
            another,
            if (reason == UnreadableReason.wrongTemplate && saved != null)
              SecondaryButton(
                label: texts.statementFixTemplate,
                onPressed: isRunning ? null : () => _run(_makeTemplate(saved)),
              ),
            if (reason == UnreadableReason.wrongTemplate)
              SecondaryButton(
                label: texts.statementCreateTemplate,
                onPressed: isRunning ? null : () => _run(_makeTemplate()),
              ),
            // Else there is nothing to read again.
            if (isAgain && state.file.size != null)
              SecondaryButton(
                label: texts.tryAgain,
                onPressed: () => _run(_import.retry()),
              ),
          ],
        );
      case StatementPreview(:final result?)
          when result.alreadyImportedAt != null:
        final at = inTimeZone(result.alreadyImportedAt!, widget.timeZone);

        return screen([already(at)], [another]);
      case StatementPreview()
          when error?.code == DomainErrorCode.fileAlreadyImported:
        return screen(
          [already(DateTime.parse(error!.params['date']! as String))],
          [another],
        );
      case StatementPreview(:final needsConsent)
          when needsConsent && !state.isEmpty:
        final (:title, :text) = signatureText(texts, state.signature)!;

        return screen(
          [WarningBlock(tone: Tone.bad, title: title, text: text)],
          [
            another,
            MainButton(
              label: isRunning
                  ? texts.statementChecking
                  : texts.statementAnyway,
              isDestructive: true,
              onPressed: isRunning
                  ? null
                  : () => _run(_import.check(state, importAnyway: true)),
            ),
          ],
        );
      case StatementPreview():
        final saved = templates
            ?.where((saved) => saved.id == state.templateId)
            .firstOrNull;

        return StatementPreviewView(
          preview: state,
          accountName: accountName ?? texts.transactionNoAccount,
          template: saved?.template,
          today: today,
          balance: switch (balances[state.file.accountId]) {
            null => null,
            final now => (
              now: now.available,
              day: dayOf(inTimeZone(now.asOf, widget.timeZone)),
            ),
          },
          onBack: _handleBack,
          refusal:
              _refusal(texts, error, isOffline: isOffline) ??
              // The connection was lost before the check, and is back.
              (state.result == null && !state.isEmpty && !isRunning
                  ? WarningBlock(
                      tone: Tone.warn,
                      title: texts.statementUnchecked,
                      text: texts.statementUncheckedText,
                    )
                  : null),
          actions: [
            if (state.isEmpty)
              another
            else if (state.canImport)
              MainButton(
                label: isRunning
                    ? texts.statementImporting
                    : state.statement.unparsed.isEmpty || !hasNew(state)
                    ? texts.statementImport
                    : texts.statementImportRest,
                onPressed: isRunning || isOffline
                    ? null
                    : () => _handleImport(state),
              )
            else
              MainButton(
                label: isRunning ? texts.statementChecking : texts.tryAgain,
                onPressed: isRunning || isOffline
                    ? null
                    : () => _run(_import.check(state)),
              ),
            // With another one the import that may be done would not be known.
            if (saved != null)
              SecondaryButton(
                label: texts.statementFixTemplate,
                onPressed: isRunning || _mayBeImported
                    ? null
                    : () => _run(_makeTemplate(saved)),
              ),
          ],
        );
      case StatementImported(:final preview):
        return StatementDone(
          preview: preview,
          today: today,
          onReview: () => _handleOpen(widget.onReview),
          onFeed: () => _handleOpen(widget.onFeed),
          onAgain: _forget,
        );
    }
  }

  /// Null when there is nothing to say.
  Widget? _refusal(
    AppLocalizations texts,
    DomainError? error, {
    required bool isOffline,
  }) {
    if (isOffline) {
      return RefusalBlock(
        code: DomainErrorCode.connectionNeeded,
        unavailableText: _mayBeImported
            ? texts.statementMaybe
            : texts.statementOffline,
      );
    }

    return switch (error?.code) {
      // The connection is back.
      null || DomainErrorCode.connectionNeeded => null,
      DomainErrorCode.notFound => Semantics(
        liveRegion: true,
        child: WarningBlock(
          tone: Tone.bad,
          title: texts.historyAccountGone,
          text: texts.historyAccountGoneText,
        ),
      ),
      // Of the choice of a file.
      DomainErrorCode.couldNotReadFile => Semantics(
        liveRegion: true,
        child: WarningBlock(
          tone: Tone.bad,
          title: refusedFileText(texts, error!),
          text: texts.statementNothing,
        ),
      ),
      final code => RefusalBlock(
        code: code,
        unavailableText: _mayBeImported
            ? texts.statementMaybe
            : texts.statementNothing,
      ),
    };
  }

  Widget _buildPassword(AppLocalizations texts, {required bool isWrong}) =>
      AppCard(
        child: LabeledField(
          label: texts.statementPassword,
          controller: _password,
          hint: texts.statementPasswordHint,
          error: isWrong ? texts.statementPasswordWrong : null,
          obscureText: true,
          isVerbatim: true,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _handlePassword(),
        ),
      );

  Widget _buildTemplates(List<SavedStatementTemplate> templates) => AppCard(
    hasRows: true,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpace.inline,
      children: [
        for (final (:id, :template) in templates)
          Entry(
            title: statementTemplateName(template),
            text: template.fileType.name.toUpperCase(),
            onTap: () => _run(_import.retry(templateId: id)),
          ),
      ],
    ),
  );
}

class _Reading extends StatelessWidget {
  const _Reading();

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final ThemeData(:colorScheme, :textTheme) = Theme.of(context);

    return Semantics(
      liveRegion: true,
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSpace.betweenCards,
          children: [
            WholeWords(texts.statementReading, style: textTheme.titleLarge!),
            ExcludeSemantics(
              child: LinearProgressIndicator(
                minHeight: 12,
                borderRadius: const BorderRadius.all(AppRadius.chip),
                color: colorScheme.primary,
                backgroundColor: colorScheme.primaryContainer,
              ),
            ),
            Text(
              texts.statementReadingText,
              style: textTheme.bodyMedium?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
