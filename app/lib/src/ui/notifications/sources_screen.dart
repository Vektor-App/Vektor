import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../capture/notification_channel.dart';
import '../../local/account.dart';
import '../../local/auth.dart';
import '../../local/template_row.dart';
import '../../local/time_zone.dart';
import '../../local/user_data.dart';
import '../app_card.dart';
import '../card_columns.dart';
import '../control.dart';
import '../day_text.dart';
import '../empty_state.dart';
import '../pill.dart';
import '../screen_layout.dart';
import '../theme.dart';
import '../tone.dart';
import '../warning_block.dart';
import '../whole_words.dart';
import 'capture_warnings.dart';
import 'connect_screen.dart';
import 'source_screen.dart';

/// The apps whose notifications are read on this device (UC-13).
class SourcesScreen extends StatelessWidget {
  const SourcesScreen({
    required this.session,
    required this.currency,
    required this.timeZone,
    required this.channel,
    required this.apps,
    required this.onReview,
    required this.onStatement,
    super.key,
  });

  final Session session;

  /// The primary one.
  final Currency currency;

  /// Of the user.
  final String timeZone;

  /// Null where no notifications are read.
  final NotificationChannel? channel;

  /// Those on this phone, by the package. Empty: not known.
  final Future<Map<String, String>> apps;

  /// Opens the "review" queue.
  final VoidCallback onReview;

  /// Opens the import of a statement.
  final VoidCallback onStatement;

  void _handleConnect(
    BuildContext context,
    NotificationChannel channel, {
    ConnectStep first = ConnectStep.read,
    ConnectStep last = ConnectStep.apps,
  }) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => ConnectScreen(
        session: session,
        currency: currency,
        channel: channel,
        first: first,
        last: last,
      ),
    ),
  );

  void _handleOpen(
    BuildContext context,
    NotificationSource source, {
    required bool isGone,
  }) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => SourceScreen(
        session: session,
        currency: currency,
        timeZone: timeZone,
        package: source.package,
        isGone: isGone,
        onReview: onReview,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final data = session.data;
    final channel = this.channel;

    if (channel == null) {
      return ScreenLayout(
        header: BackHeader(title: texts.sources),
        children: [
          EmptyState(
            title: texts.sourcesAndroid,
            text: texts.sourcesAndroidText,
            action: (label: texts.statementTitle, onPressed: onStatement),
          ),
        ],
      );
    }

    return StreamBuilder(
      stream: channel.accessGranted,
      builder: (_, access) => StreamBuilder(
        stream: data.notificationSources,
        builder: (_, sources) => StreamBuilder(
          stream: data.allAccounts,
          builder: (_, accounts) => StreamBuilder(
            stream: data.templates,
            builder: (_, templates) => StreamBuilder(
              stream: data.droppedCounts,
              builder: (_, dropped) => FutureBuilder(
                future: apps,
                builder: (_, apps) => StreamBuilder(
                  // Tells when everything has come.
                  stream: data.engine.status,
                  builder: (context, _) {
                    final all = sources.data;
                    // Before the first answer nobody knows that it is off.
                    final isOff = access.hasError || !(access.data ?? true);
                    final header = BackHeader(
                      title: texts.sources,
                      subtitle: texts.sourcesThisPhone,
                    );

                    if (all == null || !data.isLoaded && all.isEmpty) {
                      return ScreenLayout(
                        header: header,
                        children: [AppCard(child: Text(texts.devicesLoading))],
                      );
                    }

                    final own = [
                      for (final source in all)
                        if (source.deviceId == session.deviceId.value) source,
                    ];

                    if (own.isEmpty) {
                      return ScreenLayout(
                        header: header,
                        children: [
                          CardGroup(
                            children: [
                              EmptyState(
                                title: texts.sourcesNone,
                                text: texts.sourcesNoneText,
                                action: (
                                  label: texts.sourcesConnect,
                                  onPressed: () =>
                                      _handleConnect(context, channel),
                                ),
                              ),

                              // Only the phone can take it back.
                              if (access.data ?? false)
                                WarningBlock(
                                  tone: Tone.info,
                                  title: texts.sourcesAccessLeft,
                                  text: texts.sourcesAccessLeftText,
                                  actions: [
                                    TextButton(
                                      onPressed: channel.openAccessSettings,
                                      child: Text(texts.connectOpenSettings),
                                    ),
                                  ],
                                ),

                              if (all.isNotEmpty)
                                ButtonNote(texts.sourcesEachPhone),
                            ],
                          ),
                        ],
                      );
                    }

                    bool isGone(NotificationSource source) =>
                        (apps.data ?? const {}).isNotEmpty &&
                        !apps.data!.containsKey(source.package);

                    return ScreenLayout(
                      header: header,
                      actions: [
                        if (all.length > own.length)
                          ButtonNote(texts.sourcesEachPhone),
                        SecondaryButton(
                          label: texts.sourcesConnectAnother,
                          onPressed: () => _handleConnect(
                            context,
                            channel,
                            first: isOff
                                ? ConnectStep.access
                                : ConnectStep.apps,
                          ),
                        ),
                      ],
                      children: [
                        if (isOff)
                          WarningBlock(
                            tone: Tone.bad,
                            title: texts.sourcesOff,
                            text: texts.sourcesOffText,
                            actions: [
                              TextButton(
                                onPressed: () => _handleConnect(
                                  context,
                                  channel,
                                  first: ConnectStep.access,
                                  last: ConnectStep.awake,
                                ),
                                child: Text(texts.sourcesRestore),
                              ),
                            ],
                          ),

                        for (final source in own)
                          StreamBuilder(
                            stream: data.feed,
                            builder: (_, feed) => _SourceCard(
                              source: source,
                              account: accounts.data
                                  ?.where(
                                    (account) => account.id == source.accountId,
                                  )
                                  .firstOrNull,
                              hasTemplate:
                                  templates.data?.any(
                                    (saved) => saved.id == source.templateId,
                                  ) ??
                                  false,
                              isGone: isGone(source),
                              isOff: isOff,
                              dropped: dropped.data?[source.package] ?? 0,
                              now: inTimeZone(data.now(), timeZone),
                              timeZone: timeZone,
                              onTap: () => _handleOpen(
                                context,
                                source,
                                isGone: isGone(source),
                              ),
                              silentDays: isGone(source) || isOff
                                  ? null
                                  : silentDaysOf(source, feed.data?.view),
                              data: data,
                              onCheck: () => openAccess(
                                context,
                                session: session,
                                currency: currency,
                                channel: channel,
                                isCheck: true,
                              ),
                              onBalance: (account) => openBalance(
                                context,
                                data: data,
                                currency: currency,
                                timeZone: timeZone,
                                account: account,
                              ),
                            ),
                          ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SourceCard extends StatelessWidget {
  const _SourceCard({
    required this.source,
    required this.account,
    required this.hasTemplate,
    required this.isGone,
    required this.isOff,
    required this.dropped,
    required this.now,
    required this.timeZone,
    required this.onTap,
    required this.silentDays,
    required this.data,
    required this.onCheck,
    required this.onBalance,
  });

  final NotificationSource source;
  final Account? account;
  final bool hasTemplate;

  /// The app is not on the phone.
  final bool isGone;

  /// Nothing is read on this phone.
  final bool isOff;
  final int dropped;

  /// On the clocks of [timeZone].
  final DateTime now;
  final String timeZone;
  final VoidCallback onTap;

  /// Null: there is nothing to warn about.
  final int? silentDays;
  final UserData data;
  final VoidCallback onCheck;
  final ValueChanged<Account> onBalance;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final ThemeData(:colorScheme, :textTheme) = Theme.of(context);
    final muted = textTheme.bodySmall!.copyWith(
      color: colorScheme.onSurfaceVariant,
    );
    final last = source.lastNotificationAt;
    final isRead = !isGone && !isOff;
    final silentDays = this.silentDays;
    // It is in the second currency, and that module is off (UC-24).
    final isHidden = account == null && source.accountId != null;

    return AppCard(
      hasRows: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Control(
            onTap: onTap,
            padding: const EdgeInsets.symmetric(
              horizontal: AppCard.rowPadding,
              vertical: AppSpace.inline,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSpace.inline,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // With a long name or a large font the state goes to the next
                    // line.
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: AppSpace.inline,
                      children: [
                        WholeWords(
                          source.appLabel,
                          style: textTheme.titleMedium!,
                        ),

                        Pill(
                          label: silentDays != null
                              ? texts.sourceSilent(silentDays)
                              : isRead
                              ? texts.sourceRead
                              : texts.sourceNotRead,
                          tone: isRead && silentDays == null
                              ? Tone.ok
                              : Tone.warn,
                        ),
                      ],
                    ),

                    Text(
                      [
                        account?.name ??
                            (isHidden
                                ? texts.secondCurrency
                                : texts.sourceNoAccount),
                        if (!hasTemplate) texts.sourceNoTemplate,
                      ].join(', '),
                      style: muted,
                    ),
                  ],
                ),

                if (isGone)
                  AtMost.of(Text(texts.sourceGone, style: textTheme.bodySmall))
                else if (isHidden)
                  AtMost.of(
                    Text(texts.sourceAccountHidden, style: textTheme.bodySmall),
                  )
                else if (account == null)
                  AtMost.of(
                    Text(texts.sourceNoAccountText, style: textTheme.bodySmall),
                  ),

                _Line(
                  label: texts.sourceLast,
                  value: last == null
                      ? texts.sourceNever
                      : momentText(context, inTimeZone(last, timeZone), now),
                ),

                if (source.warningHidden && isRead)
                  Text(texts.silenceHidden, style: muted),

                if (dropped > 0)
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        texts.sourceDropped(dropped),
                        style: textTheme.bodyMedium,
                      ),

                      Text(texts.sourceDroppedShort, style: muted),
                    ],
                  ),
              ],
            ),
          ),

          if (silentDays != null)
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppCard.rowPadding,
              ),
              child: _Silence(
                data: data,
                source: source,
                account: account,
                onCheck: onCheck,
                onBalance: onBalance,
              ),
            ),
        ],
      ),
    );
  }
}

/// What to do about an app that is silent.
class _Silence extends StatelessWidget {
  const _Silence({
    required this.data,
    required this.source,
    required this.account,
    required this.onCheck,
    required this.onBalance,
  });

  final UserData data;
  final NotificationSource source;

  /// Null: there is no balance to enter.
  final Account? account;
  final VoidCallback onCheck;
  final ValueChanged<Account> onBalance;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final account = this.account;
    final buttons = [
      SecondaryButton(
        label: texts.silenceCheck,
        semanticsLabel: '${texts.silenceCheck}: ${source.appLabel}',
        onPressed: onCheck,
      ),

      if (account != null)
        SecondaryButton(
          label: texts.feedEnterBalance,
          semanticsLabel: texts.feedEnterBalanceOf(account.name),
          onPressed: () => onBalance(account),
        ),
    ];

    return HideSilence(
      data: data,
      source: source,
      builder: (onHide) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpace.inline,
        children: [
          AtMost.of(
            Text(
              texts.silenceText,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ),

          // In a column when half of the card is not enough for a label.
          LayoutBuilder(
            builder: (context, constraints) {
              final half = (constraints.maxWidth - AppSpace.inline) / 2;
              final fits = buttons.every(
                (button) => button.widthIn(context) <= half,
              );

              return Flex(
                direction: fits ? Axis.horizontal : Axis.vertical,
                crossAxisAlignment: fits
                    ? CrossAxisAlignment.center
                    : CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                spacing: AppSpace.inline,
                children: [
                  for (final button in buttons)
                    fits ? Expanded(child: button) : button,
                ],
              );
            },
          ),

          AtMost.of(
            TextButton(
              onPressed: onHide,
              child: Text(
                texts.silenceHide,
                semanticsLabel: '${texts.silenceHide}: ${source.appLabel}',
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final ThemeData(:colorScheme, :textTheme) = Theme.of(context);

    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      spacing: AppSpace.inline,
      children: [
        Text(
          label,
          style: textTheme.bodyMedium?.copyWith(
            color: colorScheme.onSurfaceVariant,
          ),
        ),

        Text(
          value,
          style: textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
        ),
      ],
    );
  }
}
