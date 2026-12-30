import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/auth.dart';
import '../../local/time_zone.dart';
import '../app_card.dart';
import '../app_scope.dart';
import '../entry.dart';
import '../more/sign_out_screen.dart';
import '../refusal_block.dart';
import '../screen_layout.dart';
import '../seen_whole.dart';
import '../single_action.dart';
import '../theme.dart';
import '../tone.dart';
import '../warning_block.dart';
import '../whole_words.dart';
import 'delete_me_screen.dart';

/// The export of all data, the sign-out and the deletion of the user (UC-25).
class DataScreen extends StatefulWidget {
  const DataScreen({required this.session, super.key});

  final Session session;

  @override
  State<DataScreen> createState() => _DataScreenState();
}

class _DataScreenState extends State<DataScreen> with SingleAction {
  late final _unsent = widget.session.db.watchUnsentCount();

  /// Ends the export that runs.
  var _cancel = Completer<void>();

  /// What the last export has done with the file. Null: there was none, or the
  /// user did not want one.
  bool? _isSaved;

  @override
  void dispose() {
    // No dialog asks for a place when the screen is closed.
    _handleCancel();
    super.dispose();
  }

  void _handleCancel() {
    if (!_cancel.isCompleted) _cancel.complete();
  }

  void _handleExport() {
    final session = widget.session;
    final files = AppScope.of(context).files;
    final cancel = Completer<void>();
    final date = dayOf(session.now());

    start(() async {
      _cancel = cancel;
      _isSaved = null;

      try {
        await session.checkOnline();
        final hasPlace = await files.save(
          'vektor-export-$date.json',
          session.api.export(abort: cancel.future),
        );
        if (hasPlace) _isSaved = true;
      } on DomainError {
        if (!cancel.isCompleted) rethrow;
      } on Exception {
        _isSaved = false;
      }
    });
  }

  Future<void> _handleDelete() async {
    final wantsExport = await Navigator.of(context).push(
      MaterialPageRoute<bool>(
        builder: (_) => DeleteMeScreen(session: widget.session),
      ),
    );

    if (wantsExport == true && mounted) _handleExport();
  }

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final ThemeData(:colorScheme, :textTheme) = Theme.of(context);
    final muted = textTheme.bodyMedium?.copyWith(
      color: colorScheme.onSurfaceVariant,
    );

    return StreamBuilder(
      stream: _unsent,
      builder: (context, snapshot) {
        final unsent = snapshot.data ?? 0;

        return buildAction(({
          required isRunning,
          required isEdited,
          required error,
        }) {
          if (isRunning) {
            return ScreenLayout(
              header: BackHeader(title: texts.dataTitle),
              actions: [
                TextButton(
                  onPressed: _handleCancel,
                  child: Text(texts.dataExportCancel),
                ),
              ],
              children: [
                Semantics(
                  liveRegion: true,
                  child: AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: AppSpace.betweenCards,
                      children: [
                        WholeWords(
                          texts.dataExportRunning,
                          style: textTheme.titleLarge!,
                        ),
                        ExcludeSemantics(
                          child: LinearProgressIndicator(
                            minHeight: 12,
                            borderRadius: const BorderRadius.all(
                              AppRadius.chip,
                            ),
                            color: colorScheme.primary,
                            backgroundColor: colorScheme.primaryContainer,
                          ),
                        ),
                        Text(texts.dataExportRunningText, style: muted),
                      ],
                    ),
                  ),
                ),
              ],
            );
          }

          return ScreenLayout(
            header: BackHeader(title: texts.dataTitle),
            actions: [
              TextButton(
                onPressed: _handleDelete,
                style: controlStyle(colorScheme, content: colorScheme.error),
                child: Text(texts.dataDelete, textAlign: TextAlign.center),
              ),
            ],
            children: [
              if (error != null)
                RefusalBlock(
                  code: error.code,
                  unavailableText: error.code == DomainErrorCode.loginBusy
                      ? texts.dataExportBusy
                      : null,
                )
              else if (_isSaved case final isSaved?)
                SeenWhole(
                  child: Semantics(
                    liveRegion: true,
                    child: isSaved
                        // A browser does not tell whether it was saved.
                        ? WarningBlock(
                            tone: Tone.ok,
                            title: kIsWeb
                                ? texts.dataExportInBrowser
                                : texts.templateExported,
                          )
                        : WarningBlock(
                            tone: Tone.bad,
                            title: texts.templateNotExported,
                            text: texts.templateNotExportedText,
                          ),
                  ),
                ),
              if (unsent > 0)
                WarningBlock(
                  tone: Tone.bad,
                  title: texts.dataExportUnsent(unsent),
                  text: texts.signOutUnsentText,
                ),
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: AppSpace.betweenCards,
                  children: [
                    WholeWords(texts.dataYours, style: textTheme.titleMedium!),
                    Text(texts.dataExportText, style: muted),
                    SecondaryButton(
                      label: error == null
                          ? texts.templateExport
                          : texts.tryAgain,
                      onPressed: _handleExport,
                    ),
                  ],
                ),
              ),
              AppCard(
                hasRows: true,
                child: Entry(
                  title: texts.signOut,
                  text: texts.signOutText,
                  onTap: () => signOut(context),
                ),
              ),
            ],
          );
        });
      },
    );
  }
}
