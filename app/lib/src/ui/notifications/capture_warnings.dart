import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../capture/notification_channel.dart';
import '../../local/account.dart';
import '../../local/auth.dart';
import '../../local/template_row.dart';
import '../../local/user_data.dart';
import '../entry/balance_screen.dart';
import '../refusal_block.dart';
import '../seen_whole.dart';
import '../single_action.dart';
import '../theme.dart';
import '../tone.dart';
import '../warning_block.dart';
import 'connect_screen.dart';
import 'source_screen.dart';

/// From so many shown notifications of one app on there is a warning: Android
/// keeps at most 50 of an app, and a new one over that is lost.
const crowdedFrom = 40;

/// For how many days the app of [source] is silent. Null when there is nothing
/// to warn about.
int? silentDaysOf(NotificationSource source, FeedView? feed) =>
    source.warningHidden
    ? null
    : feed?.warnings
          .whereType<Silence>()
          .where(
            (silence) =>
                silence.deviceId == source.deviceId &&
                silence.package == source.package,
          )
          .firstOrNull
          ?.days;

/// Where the user gives the access back. With [isCheck] it is there, and an app is
/// silent all the same.
void openAccess(
  BuildContext context, {
  required Session session,
  required Currency currency,
  required NotificationChannel channel,
  bool isCheck = false,
}) => Navigator.of(context).push(
  MaterialPageRoute<void>(
    builder: (_) => ConnectScreen(
      session: session,
      currency: currency,
      channel: channel,
      first: ConnectStep.access,
      last: isCheck ? ConnectStep.access : ConnectStep.awake,
      isCheck: isCheck,
    ),
  ),
);

/// What can be wrong with the apps that are read on this phone (UC-13).
class CaptureWarnings extends StatelessWidget {
  const CaptureWarnings({
    required this.session,
    required this.currency,
    required this.timeZone,
    required this.channel,
    required this.onReview,
    required this.builder,
    this.package,
    super.key,
  });

  final Session session;

  /// The primary one.
  final Currency currency;

  /// Of the user.
  final String timeZone;
  final NotificationChannel channel;

  /// Opens the "review" queue.
  final VoidCallback? onReview;

  /// On the page of this app only what is wrong with it.
  final String? package;
  final Widget Function(List<Widget> warnings) builder;

  /// An empty list: not known.
  static bool _isGone(NotificationSource source, List<AppInfo>? apps) =>
      apps != null &&
      apps.isNotEmpty &&
      apps.every((app) => app.package != source.package);

  void _handleAccess(BuildContext context, {bool isCheck = false}) =>
      openAccess(
        context,
        session: session,
        currency: currency,
        channel: channel,
        isCheck: isCheck,
      );

  void _handleOpen(BuildContext context, NotificationSource source) =>
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => SourceScreen(
            session: session,
            currency: currency,
            timeZone: timeZone,
            package: source.package,
            isGone: true,
            onReview: onReview,
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final data = session.data;

    return StreamBuilder(
      stream: channel.accessGranted,
      builder: (_, access) => StreamBuilder(
        stream: channel.shownCounts,
        builder: (_, shown) => StreamBuilder(
          stream: data.notificationSources,
          builder: (_, sources) => StreamBuilder(
            stream: data.accounts,
            builder: (_, accounts) => StreamBuilder(
              stream: data.feed,
              builder: (context, feed) {
                final texts = AppLocalizations.of(context);
                final own = [
                  for (final source
                      in sources.data ?? const <NotificationSource>[])
                    if (source.deviceId == session.deviceId.value &&
                        (package ?? source.package) == source.package)
                      source,
                ];
                // Before the first answer nobody knows that it is off.
                final isOff = access.hasError || !(access.data ?? true);
                final silent = [
                  // Without the access nothing can come.
                  if (access.data ?? false)
                    for (final source in own)
                      if (silentDaysOf(source, feed.data?.view)
                          case final days?)
                        (source, days),
                ];

                return StreamBuilder(
                  // It takes a while, so only when it is needed.
                  stream: silent.isEmpty ? null : channel.installedApps,
                  builder: (context, apps) => builder([
                    if (isOff && own.isNotEmpty)
                      WarningBlock(
                        tone: Tone.bad,
                        icon: Icons.notifications_none_rounded,
                        title: texts.sourcesOff,
                        actions: [
                          TextButton(
                            onPressed: () => _handleAccess(context),
                            child: Text(texts.sourcesRestore),
                          ),
                        ],
                      ),

                    for (final source in own)
                      if (shown.data?[source.package] case final count?
                          when count >= crowdedFrom)
                        _CrowdedBlock(appLabel: source.appLabel, count: count),

                    if (apps.hasData || apps.hasError)
                      for (final (source, days) in silent)
                        if (_isGone(source, apps.data) case final isGone
                            // The page of the app says it itself.
                            when !isGone || package == null)
                          _SilenceBlock(
                            key: ValueKey(source.package),
                            data: data,
                            currency: currency,
                            timeZone: timeZone,
                            source: source,
                            account: accounts.data
                                ?.where(
                                  (account) => account.id == source.accountId,
                                )
                                .firstOrNull,
                            days: days,
                            isGone: isGone,
                            onNext: () => isGone
                                ? _handleOpen(context, source)
                                : _handleAccess(context, isCheck: true),
                          ),
                  ]),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

/// The next notification of the app can be lost. It goes when the user has
/// removed some of them.
class _CrowdedBlock extends StatelessWidget {
  const _CrowdedBlock({required this.appLabel, required this.count});

  final String appLabel;
  final int count;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);

    return WarningBlock(
      tone: Tone.warn,
      icon: Icons.notifications_none_rounded,
      title: texts.crowdedTitle(appLabel),
      text: texts.crowdedText(count),
    );
  }
}

class _SilenceBlock extends StatelessWidget {
  const _SilenceBlock({
    required this.data,
    required this.currency,
    required this.timeZone,
    required this.source,
    required this.account,
    required this.days,
    required this.isGone,
    required this.onNext,
    super.key,
  });

  final UserData data;
  final Currency currency;
  final String timeZone;
  final NotificationSource source;

  /// Null: there is no balance to enter.
  final Account? account;
  final int days;

  /// The app is not on the phone.
  final bool isGone;

  /// Checks the access, or opens the page of an app that is gone.
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final title = texts.silenceTitle(source.appLabel, days);
    final next = isGone ? texts.transferOpen : texts.silenceCheck;

    return HideSilence(
      data: data,
      source: source,
      builder: (onHide) => WarningBlock(
        tone: Tone.warn,
        icon: Icons.notifications_none_rounded,
        title: title,
        text: isGone ? texts.sourceGone : texts.silenceText,
        actions: [
          TextButton(
            onPressed: onNext,
            child: Text(next, semanticsLabel: '$next: $title'),
          ),

          if (account case final account?)
            TextButton(
              onPressed: () => openBalance(
                context,
                data: data,
                currency: currency,
                timeZone: timeZone,
                account: account,
              ),
              child: Text(
                texts.feedEnterBalance,
                semanticsLabel: texts.feedEnterBalanceOf(account.name),
              ),
            ),

          TextButton(
            onPressed: onHide,
            child: Text(
              texts.silenceHide,
              semanticsLabel: '${texts.silenceHide}: $title',
            ),
          ),
        ],
      ),
    );
  }
}

void openBalance(
  BuildContext context, {
  required UserData data,
  required Currency currency,
  required String timeZone,
  required Account account,
}) => Navigator.of(context).push(
  MaterialPageRoute<void>(
    builder: (_) => BalanceScreen(
      data: data,
      currency: currency,
      timeZone: timeZone,
      account: account,
    ),
  ),
);

/// Hides the warning until the next notification of the app.
class HideSilence extends StatefulWidget {
  const HideSilence({
    required this.data,
    required this.source,
    required this.builder,
    super.key,
  });

  final UserData data;
  final NotificationSource source;

  /// [onHide] is null while it runs.
  final Widget Function(VoidCallback? onHide) builder;

  @override
  State<HideSilence> createState() => _HideSilenceState();
}

class _HideSilenceState extends State<HideSilence> with SingleAction {
  void _handleHide() {
    final HideSilence(:data, :source) = widget;

    start(
      () => data.submit(
        SaveNotificationSource(
          data.newCommandId(),
          package: source.package,
          appLabel: source.appLabel,
          templateId: source.templateId,
          accountId: source.accountId,
          silenceDays: source.silenceDays,
          warningHidden: true,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => StreamBuilder(
    stream: widget.data.engine.status,
    builder: (context, status) => buildAction(
      ({required isRunning, required isEdited, required error}) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpace.inline,
        children: [
          // The connection can be back.
          if (error != null &&
              !(error.code == DomainErrorCode.connectionNeeded &&
                  (status.data?.online ?? false)))
            SeenWhole(child: RefusalBlock(code: error.code)),

          widget.builder(isRunning ? null : _handleHide),
        ],
      ),
    ),
  );
}
