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

/// Where the user gives the access back, or sees that it is there.
void openAccess(
  BuildContext context, {
  required Session session,
  required Currency currency,
  required NotificationChannel channel,
}) => Navigator.of(context).push(
  MaterialPageRoute<void>(
    builder: (_) => ConnectScreen(
      session: session,
      currency: currency,
      channel: channel,
      first: ConnectStep.access,
      last: ConnectStep.awake,
    ),
  ),
);

/// What can be wrong with the apps that are read on this phone, for the feed
/// (UC-13).
class CaptureWarnings extends StatelessWidget {
  const CaptureWarnings({
    required this.session,
    required this.currency,
    required this.timeZone,
    required this.channel,
    required this.builder,
    super.key,
  });

  final Session session;

  /// The primary one.
  final Currency currency;

  /// Of the user.
  final String timeZone;
  final NotificationChannel channel;
  final Widget Function(List<Widget> warnings) builder;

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
                    if (source.deviceId == session.deviceId.value) source,
                ];
                // Before the first answer nobody knows that it is off.
                final isOff = access.hasError || !(access.data ?? true);
                void handleAccess() => openAccess(
                  context,
                  session: session,
                  currency: currency,
                  channel: channel,
                );

                return builder([
                  if (isOff && own.isNotEmpty)
                    WarningBlock(
                      tone: Tone.bad,
                      icon: Icons.notifications_none_rounded,
                      title: texts.sourcesOff,
                      actions: [
                        TextButton(
                          onPressed: handleAccess,
                          child: Text(texts.sourcesRestore),
                        ),
                      ],
                    ),

                  for (final source in own)
                    if (shown.data?[source.package] case final count?
                        when count >= crowdedFrom)
                      CrowdedBlock(appLabel: source.appLabel, count: count),

                  for (final source in own)
                    if (silentDaysOf(source, feed.data?.view) case final days?)
                      _SilenceBlock(
                        key: ValueKey(source.package),
                        data: data,
                        currency: currency,
                        timeZone: timeZone,
                        source: source,
                        account: accounts.data
                            ?.where((account) => account.id == source.accountId)
                            .firstOrNull,
                        days: days,
                        onCheck: handleAccess,
                      ),
                ]);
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
class CrowdedBlock extends StatelessWidget {
  const CrowdedBlock({required this.appLabel, required this.count, super.key});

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
    required this.onCheck,
    super.key,
  });

  final UserData data;
  final Currency currency;
  final String timeZone;
  final NotificationSource source;

  /// Null: there is no balance to enter.
  final Account? account;
  final int days;
  final VoidCallback onCheck;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final title = texts.silenceTitle(source.appLabel, days);

    return HideSilence(
      data: data,
      source: source,
      builder: (onHide) => WarningBlock(
        tone: Tone.warn,
        icon: Icons.notifications_none_rounded,
        title: title,
        text: texts.silenceText,
        actions: [
          TextButton(
            onPressed: onCheck,
            child: Text(
              texts.silenceCheck,
              semanticsLabel: '${texts.silenceCheck}: $title',
            ),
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
              texts.transferHide,
              semanticsLabel: '${texts.transferHide}: $title',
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
  Widget build(BuildContext context) => buildAction(
    ({required isRunning, required isEdited, required error}) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpace.inline,
      children: [
        if (error != null) SeenWhole(child: RefusalBlock(code: error.code)),

        widget.builder(isRunning ? null : _handleHide),
      ],
    ),
  );
}
