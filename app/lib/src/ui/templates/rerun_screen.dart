import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../capture/notification_ingest.dart';
import '../app_card.dart';
import '../empty_state.dart';
import '../entry.dart';
import '../screen_layout.dart';
import '../theme.dart';
import '../tone.dart';
import '../warning_block.dart';

/// What a saved template has made of the saved notifications of its app
/// (UC-17.6). Closes with true when the user is done with the template too.
class RerunScreen extends StatefulWidget {
  const RerunScreen({
    required this.name,
    required this.report,
    required this.onRepeat,
    required this.onReview,
    this.onAccount,
    this.isAfterTemplate = true,
    super.key,
  });

  /// Of the app.
  final String name;

  /// It runs already, and goes on when the screen is left.
  final Future<RerunReport> report;

  /// Nothing is recorded twice.
  final Future<RerunReport> Function() onRepeat;

  /// Opens the "review" queue. Null: it is under the template.
  final VoidCallback? onReview;

  /// Lets the user choose the account of the app. True: it is chosen.
  final Future<bool> Function()? onAccount;

  /// The template is under it. Else the app is.
  final bool isAfterTemplate;

  @override
  State<RerunScreen> createState() => _RerunScreenState();
}

class _RerunScreenState extends State<RerunScreen> {
  late var _report = widget.report;

  void _handleRepeat() => setState(() {
    _report = widget.onRepeat()..ignore();
  });

  Future<void> _handleAccount(Future<bool> Function() onAccount) async {
    final isChosen = await onAccount();

    if (mounted && isChosen) _handleRepeat();
  }

  void _handleReview(VoidCallback onReview) {
    Navigator.of(context).popUntil((route) => route.isFirst);
    onReview();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _report,
    builder: (context, snapshot) {
      final texts = AppLocalizations.of(context);
      final report = snapshot.data;
      final isRunning = snapshot.connectionState != ConnectionState.done;
      final hasReview =
          report != null && report.recorded + report.unrecognized > 0;
      final back = SecondaryButton(
        label: widget.isAfterTemplate ? texts.rerunBack : texts.back,
        onPressed: () => Navigator.of(context).pop(),
      );
      void close() => Navigator.of(context).pop(true);

      return ScreenLayout(
        header: BackHeader(title: texts.rerunTitle, subtitle: widget.name),
        actions: [
          if (isRunning)
            back
          else if (report == null) ...[
            if (snapshot.error is! RerunRefused)
              MainButton(label: texts.tryAgain, onPressed: _handleRepeat)
            else if ((snapshot.error, widget.onAccount) case (
              RerunRefused(reason: RerunRefusal.noAccount),
              final onAccount?,
            ))
              MainButton(
                label: texts.sourceChooseAccount,
                onPressed: () => _handleAccount(onAccount),
              ),
            back,
          ] else if (hasReview) ...[
            MainButton(
              label: texts.rerunReview,
              onPressed: switch (widget.onReview) {
                null => close,
                final onReview => () => _handleReview(onReview),
              },
            ),
            if (widget.onReview != null)
              TextButton(onPressed: close, child: Text(texts.rerunDone)),
          ] else
            MainButton(label: texts.rerunDone, onPressed: close),
        ],
        children: isRunning
            ? [
                Semantics(
                  liveRegion: true,
                  child: AppCard(child: Text(texts.rerunRunning)),
                ),
              ]
            : [
                Semantics(
                  liveRegion: true,
                  child: report == null
                      ? _failure(texts, snapshot.error)
                      : EmptyState(
                          title: texts.rerunNew(report.recorded),
                          text: texts.rerunText,
                          isDone: true,
                        ),
                ),
                if (report != null) _Numbers(report: report),
              ],
      );
    },
  );

  static Widget _failure(AppLocalizations texts, Object? error) {
    if (error is! RerunRefused) {
      return WarningBlock(
        tone: Tone.bad,
        title: texts.rerunFailed,
        text: texts.rerunFailedText,
      );
    }

    final (title, text) = switch (error.reason) {
      RerunRefusal.nothingSaved => (texts.rerunNone, texts.rerunNoneText),
      RerunRefusal.notChosen => (
        texts.rerunNotChosen,
        texts.rerunNotChosenText,
      ),
      RerunRefusal.noAccount => (
        texts.rerunNoAccount,
        texts.rerunNoAccountText,
      ),
    };

    return EmptyState(title: title, text: text);
  }
}

class _Numbers extends StatelessWidget {
  const _Numbers({required this.report});

  final RerunReport report;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final RerunReport(
      :waiting,
      :leftReview,
      :known,
      :unrecognized,
      :dismissed,
    ) = report;

    return AppCard(
      hasRows: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpace.inline,
        children: [
          for (final (label, count, isAlways) in [
            (texts.rerunWaiting, waiting, false),
            (texts.rerunLeft, leftReview, true),
            (texts.rerunKnown, known, true),
            (texts.rerunDismissed, dismissed, false),
            (texts.rerunUnread, unrecognized, true),
          ])
            if (isAlways || count > 0)
              Entry(title: label, value: '$count', onTap: null),
        ],
      ),
    );
  }
}
