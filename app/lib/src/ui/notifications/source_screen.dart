import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../capture/notification_ingest.dart';
import '../../local/account.dart';
import '../../local/auth.dart';
import '../../local/template_row.dart';
import '../../local/time_zone.dart';
import '../app_card.dart';
import '../app_scope.dart';
import '../command_form.dart';
import '../day_text.dart';
import '../done_message.dart';
import '../entry.dart';
import '../screen_layout.dart';
import '../templates/rerun_screen.dart';
import '../theme.dart';
import '../tone.dart';
import '../warning_block.dart';
import 'capture_warnings.dart';
import 'source_fields.dart';
import 'stop_source_screen.dart';

/// An app that is read on this device (UC-12, UC-13). With its first account or
/// another template the saved notifications are read again.
class SourceScreen extends StatefulWidget {
  const SourceScreen({
    required this.session,
    required this.currency,
    required this.timeZone,
    required this.package,
    this.onReview,
    this.isRerun = true,
    this.isGone = false,
    super.key,
  });

  final Session session;

  /// The primary one.
  final Currency currency;

  /// Of the user.
  final String timeZone;
  final String package;

  /// Opens the "review" queue. Null: it is under this screen.
  final VoidCallback? onReview;

  /// False: the screen below reads the saved notifications itself.
  final bool isRerun;

  /// The app is not on the phone.
  final bool isGone;

  @override
  State<SourceScreen> createState() => _SourceScreenState();
}

class _SourceScreenState extends State<SourceScreen> {
  /// Null: not touched.
  ({String? id})? _account;
  ({String? id})? _template;
  int? _silenceDays;

  Future<void> _handleDone(
    NotificationSource source,
    NotificationTemplate? template, {
    required bool isReadAnew,
  }) async {
    final texts = AppLocalizations.of(context);
    final SourceScreen(:session, :package, :onReview, :isRerun) = widget;
    final parser = AppScope.of(context).parser;
    final originals = await session.data.originals(package: package);
    if (!mounted || ModalRoute.isCurrentOf(context) == false) return;

    if (!isRerun || !isReadAnew || template == null || originals.isEmpty) {
      return closeWith(context, texts.sourceSaved, true);
    }

    final ingest = NotificationIngest(session, parser);
    // It can fail before the screen listens.
    final report = ingest.rerun(template)..ignore();
    await Navigator.of(context).pushReplacement(
      MaterialPageRoute<bool>(
        builder: (_) => RerunScreen(
          name: source.appLabel,
          report: report,
          onRepeat: () => ingest.rerun(template),
          onReview: onReview,
          isAfterTemplate: false,
        ),
      ),
    );
  }

  Future<void> _handleStop(NotificationSource source) async {
    final navigator = Navigator.of(context);
    final isStopped = await navigator.push(
      MaterialPageRoute<bool>(
        builder: (_) =>
            StopSourceScreen(data: widget.session.data, source: source),
      ),
    );

    if (isStopped == true && mounted) navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final data = widget.session.data;

    return StreamBuilder(
      stream: data.notificationSources,
      builder: (_, sources) => StreamBuilder(
        stream: data.accounts,
        builder: (_, accounts) => StreamBuilder(
          stream: data.templates,
          builder: (_, templates) => StreamBuilder(
            stream: data.droppedCounts,
            builder: (context, dropped) {
              final texts = AppLocalizations.of(context);
              final SourceScreen(
                :session,
                :currency,
                :timeZone,
                :package,
                :onReview,
              ) = widget;
              final source = sources.data
                  ?.where(
                    (source) =>
                        source.package == package &&
                        source.deviceId == session.deviceId.value,
                  )
                  .firstOrNull;

              if (source == null || accounts.data == null) {
                return ScreenLayout(
                  header: BackHeader(title: texts.sourceTitle),
                  children: [
                    AppCard(
                      child: Text(
                        sources.data == null || accounts.data == null
                            ? texts.devicesLoading
                            : texts.sourceStopped,
                      ),
                    ),
                  ],
                );
              }

              Widget build(List<Widget> warnings) => _buildForm(
                context,
                source,
                accounts.data!,
                [
                  for (final saved in templates.data ?? const <SavedTemplate>[])
                    if (saved.template.package == package) saved,
                ],
                dropped.data?[package] ?? 0,
                warnings,
              );

              return switch (AppScope.of(context).notifications) {
                null => build(const []),
                final channel => CaptureWarnings(
                  session: session,
                  currency: currency,
                  timeZone: timeZone,
                  channel: channel,
                  package: package,
                  onReview: onReview,
                  builder: build,
                ),
              };
            },
          ),
        ),
      ),
    );
  }

  Widget _buildForm(
    BuildContext context,
    NotificationSource source,
    List<Account> accounts,
    List<SavedTemplate> templates,
    int dropped,
    List<Widget> warnings,
  ) {
    final texts = AppLocalizations.of(context);
    final SourceScreen(:session, :currency, :timeZone) = widget;
    final data = session.data;
    final (accountId, templateId) = (
      (_account ?? (id: source.accountId)).id,
      (_template ?? (id: source.templateId)).id,
    );
    final silenceDays = _silenceDays ?? source.silenceDays;
    final isReadAnew =
        accountId != source.accountId || templateId != source.templateId;
    final missing = accounts.every((account) => account.id != accountId)
        ? texts.sourceAccountMissing
        : !isReadAnew && silenceDays == source.silenceDays
        ? texts.planUnchanged
        : null;
    final now = inTimeZone(data.now(), timeZone);
    final last = source.lastNotificationAt;

    return CommandForm(
      data: data,
      command: missing != null
          ? null
          : (id) => SaveNotificationSource(
              id,
              package: source.package,
              appLabel: source.appLabel,
              templateId: templateId,
              accountId: accountId,
              silenceDays: silenceDays,
              // It was about the threshold of before.
              warningHidden:
                  source.warningHidden && silenceDays == source.silenceDays,
            ),
      missing: missing,
      header: (isRunning) =>
          BackHeader(title: source.appLabel, subtitle: texts.sourceTitle),
      label: texts.save,
      runningLabel: texts.saving,
      onDone: () => _handleDone(
        source,
        templates
            .where((saved) => saved.id == templateId)
            .firstOrNull
            ?.template,
        isReadAnew: isReadAnew,
      ),
      secondary: ({required mayBeApplied}) => TextButton(
        onPressed: mayBeApplied ? null : () => _handleStop(source),
        style: controlStyle(
          Theme.of(context).colorScheme,
          content: Theme.of(context).colorScheme.error,
        ),
        child: Text(texts.sourceStop),
      ),
      builder: (_, _) => [
        if (widget.isGone)
          WarningBlock(
            tone: Tone.warn,
            title: texts.sourceGone,
            text: texts.sourceGoneText,
          ),

        ...warnings,

        AppCard(
          child: SourceFields(
            data: data,
            currency: currency,
            accounts: accounts,
            accountId: accountId,
            onAccount: (id) => setState(() => _account = (id: id)),
            templates: templates,
            templateId: templateId,
            onTemplate: (id) => setState(() => _template = (id: id)),
            silenceDays: silenceDays,
            onSilenceDays: (days) => setState(() => _silenceDays = days),
          ),
        ),

        AppCard(
          hasRows: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpace.inline,
            children: [
              Entry(
                title: texts.sourceLast,
                value: last == null
                    ? texts.sourceNever
                    : momentText(context, inTimeZone(last, timeZone), now),
                onTap: null,
              ),

              Entry(
                title: texts.sourceConnected,
                value: dayText(
                  context,
                  dayOf(inTimeZone(source.chosenAt, timeZone)),
                  today: dayOf(now),
                ),
                onTap: null,
              ),

              if (source.warningHidden && !widget.isGone)
                Entry(title: texts.silenceHidden, onTap: null),

              if (dropped > 0)
                Entry(
                  title: texts.sourceDropped(dropped),
                  text: texts.sourceDroppedText,
                  onTap: null,
                ),
            ],
          ),
        ),
      ],
    );
  }
}
