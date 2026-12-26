import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../capture/notification_channel.dart';
import '../../local/auth.dart';
import '../app_card.dart';
import '../screen_layout.dart';
import '../step_bar.dart';
import '../theme.dart';
import '../tone.dart';
import '../warning_block.dart';
import '../whole_words.dart';
import 'choose_apps_step.dart';

enum ConnectStep { read, restricted, access, awake, apps }

/// Connects the notifications of banks on this phone (UC-12). Closes with true
/// after the [last] step.
class ConnectScreen extends StatefulWidget {
  const ConnectScreen({
    required this.session,
    required this.currency,
    required this.channel,
    this.first = ConnectStep.read,
    this.last = ConnectStep.apps,
    this.isSetup = false,
    super.key,
  });

  final Session session;

  /// The primary one.
  final Currency currency;
  final NotificationChannel channel;
  final ConnectStep first;
  final ConnectStep last;

  /// The setup of the account ends with the choice of the apps.
  final bool isSetup;

  @override
  State<ConnectScreen> createState() => _ConnectScreenState();
}

class _ConnectScreenState extends State<ConnectScreen> {
  /// The way back goes through them.
  late final _steps = [widget.first];

  /// The user has been in the list of apps with access.
  var _isTried = false;

  void _handleBack() {
    if (_steps.length == 1) return Navigator.of(context).pop();

    setState(_steps.removeLast);
  }

  void _show(ConnectStep step) => setState(() => _steps.add(step));

  void _handleNext() {
    final step = _steps.last;

    step == widget.last
        ? Navigator.of(context).pop(true)
        : _show(ConnectStep.values[step.index + 1]);
  }

  Future<void> _handleAccess() async {
    await widget.channel.openAccessSettings();
    if (mounted) setState(() => _isTried = true);
  }

  @override
  Widget build(BuildContext context) {
    final step = _steps.last;

    return StreamBuilder(
      stream: widget.channel.accessGranted,
      builder: (context, access) => switch (step) {
        ConnectStep.read => _buildRead(context, access.data ?? false),
        ConnectStep.restricted => _buildRestricted(context),
        ConnectStep.access => _buildAccess(context, access.data ?? false),
        ConnectStep.awake => _buildAwake(context),
        ConnectStep.apps => ChooseAppsStep(
          session: widget.session,
          currency: widget.currency,
          channel: widget.channel,
          isSetup: widget.isSetup,
          header: (isRunning) => _header(
            AppLocalizations.of(context).connectChoose,
            isRunning: isRunning,
          ),
        ),
      },
    );
  }

  /// The back button of the system does the same as the arrow.
  Widget _header(String title, {bool isRunning = false}) => PopScope(
    canPop: !isRunning && _steps.length == 1,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop && !isRunning) _handleBack();
    },
    child: widget.first == widget.last
        ? BackHeader(title: title, onBack: isRunning ? () {} : _handleBack)
        : StepBar(
            step: _steps.last.index + 1,
            count: ConnectStep.values.length,
            title: title,
            leading: BackArrow(onPressed: isRunning ? null : _handleBack),
          ),
  );

  Widget _buildRead(BuildContext context, bool isGranted) {
    final texts = AppLocalizations.of(context);

    return ScreenLayout(
      header: _header(texts.connectRead),
      actions: [
        MainButton(
          label: texts.continueAction,
          // With the access there is nothing to unlock.
          onPressed: isGranted ? () => _show(ConnectStep.access) : _handleNext,
        ),

        TextButton(onPressed: _handleBack, child: Text(texts.connectNotNow)),
      ],
      children: [
        _Lines([
          for (final text in [
            texts.connectReadChosen,
            texts.connectReadHere,
            texts.connectReadKept,
            texts.connectReadServer,
          ])
            (
              Icon(
                Icons.check_rounded,
                color: Theme.of(context).colorScheme.primary,
              ),
              text,
            ),
        ]),
      ],
    );
  }

  Widget _buildRestricted(BuildContext context) {
    final texts = AppLocalizations.of(context);

    return ScreenLayout(
      header: _header(texts.connectRestricted),
      actions: [
        MainButton(
          label: texts.connectOpenSettings,
          onPressed: widget.channel.openAppSettings,
        ),

        TextButton(onPressed: _handleNext, child: Text(texts.connectDone)),
      ],
      children: [
        _numbered([
          texts.connectRestricted1,
          texts.connectRestricted2,
          texts.connectRestricted3,
        ]),

        WarningBlock(
          tone: Tone.info,
          title: texts.connectRestrictedNone,
          text: texts.connectRestrictedNoneText,
        ),

        WarningBlock(
          tone: Tone.info,
          title: texts.connectRestrictedWhy,
          text: texts.connectRestrictedWhyText,
        ),
      ],
    );
  }

  Widget _buildAccess(BuildContext context, bool isGranted) {
    final texts = AppLocalizations.of(context);

    return ScreenLayout(
      header: _header(texts.connectAccess),
      actions: [
        isGranted
            ? MainButton(label: texts.continueAction, onPressed: _handleNext)
            : MainButton(
                label: texts.connectOpenSettings,
                onPressed: _handleAccess,
              ),
      ],
      children: [
        if (isGranted || _isTried)
          Semantics(
            liveRegion: true,
            child: isGranted
                ? WarningBlock(
                    tone: Tone.ok,
                    title: texts.connectGranted,
                    text: texts.connectGrantedText,
                  )
                : WarningBlock(
                    tone: Tone.bad,
                    title: texts.connectNotGranted,
                    text: texts.connectNotGrantedText,
                    actions: [
                      TextButton(
                        onPressed: () => _show(ConnectStep.restricted),
                        child: Builder(
                          builder: (context) => WholeWords(
                            texts.connectRestricted,
                            style: DefaultTextStyle.of(context).style,
                          ),
                        ),
                      ),
                    ],
                  ),
          ),

        if (!isGranted) ...[
          _numbered([
            texts.connectAccess1,
            texts.connectAccess2,
            texts.connectAccess3,
          ]),

          WarningBlock(
            tone: Tone.info,
            title: texts.connectAccessWarning,
            text: texts.connectAccessWarningText,
          ),
        ],
      ],
    );
  }

  Widget _buildAwake(BuildContext context) {
    final texts = AppLocalizations.of(context);

    return ScreenLayout(
      header: _header(texts.connectAwake),
      actions: [
        MainButton(
          label: texts.connectOpenSettings,
          onPressed: widget.channel.openAppSettings,
        ),

        TextButton(onPressed: _handleNext, child: Text(texts.connectDone)),
      ],
      children: [
        _numbered([texts.connectAwake1, texts.connectAwake2]),

        WarningBlock(
          tone: Tone.info,
          title: texts.connectAwakeHint,
          text: texts.connectAwakeHintText,
        ),
      ],
    );
  }

  static Widget _numbered(List<String> texts) => _Lines([
    for (final (index, text) in texts.indexed) (_Number(index + 1), text),
  ]);
}

class _Number extends StatelessWidget {
  const _Number(this.number);

  final int number;

  @override
  Widget build(BuildContext context) {
    final ThemeData(:colorScheme, :textTheme) = Theme.of(context);

    return CircleAvatar(
      radius: 14,
      backgroundColor: colorScheme.primaryContainer,
      child: FittedBox(
        child: Text(
          '$number',
          style: textTheme.bodyMedium?.copyWith(
            color: colorScheme.onPrimaryContainer,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

class _Lines extends StatelessWidget {
  const _Lines(this.lines);

  final List<(Widget mark, String text)> lines;

  @override
  Widget build(BuildContext context) => AppCard(
    child: Column(
      spacing: AppSpace.betweenCards,
      children: [
        for (final (mark, text) in lines)
          MergeSemantics(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: AppSpace.betweenCards,
              children: [
                mark,

                Expanded(
                  child: WholeWords(
                    text,
                    style: Theme.of(context).textTheme.bodyLarge!,
                  ),
                ),
              ],
            ),
          ),
      ],
    ),
  );
}
