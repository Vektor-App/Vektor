import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../capture/notification_channel.dart';
import '../../local/auth.dart';
import '../../local/pair.dart';
import '../../local/settings.dart';
import '../../local/template_row.dart';
import '../../local/time_zone.dart';
import '../accounts/accounts_screen.dart';
import '../app_card.dart';
import '../app_scope.dart';
import '../auth/devices_screen.dart';
import '../data/data_screen.dart';
import '../day_text.dart';
import '../debts/debt_text.dart';
import '../debts/debts_builder.dart';
import '../debts/debts_screen.dart';
import '../entry.dart';
import '../exchange/exchange_form_screen.dart';
import '../import/statement_screen.dart';
import '../notifications/sources_screen.dart';
import '../pairs/pairs_screen.dart';
import '../scenarios/scenarios_screen.dart';
import '../section.dart';
import '../settings/settings_screen.dart';
import '../templates/templates_screen.dart';
import '../theme.dart';

class MoreSection extends StatelessWidget {
  const MoreSection({
    required this.session,
    required this.settings,
    required this.onReview,
    required this.onFeed,
    super.key,
  });

  final Session session;
  final Settings settings;

  /// Opens the "review" queue.
  final VoidCallback onReview;
  final VoidCallback onFeed;

  Future<Map<String, String>> _appLabels(
    NotificationChannel? notifications,
  ) async {
    try {
      return {
        for (final AppInfo(:package, :appLabel)
            in await notifications?.listApps() ?? const <AppInfo>[])
          package: appLabel,
      };
    } on Exception {
      return const {};
    }
  }

  void _handleTemplates(BuildContext context) {
    final appLabels = _appLabels(AppScope.of(context).notifications);

    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => TemplatesScreen(
          session: session,
          currency: settings.primaryCurrency!,
          appLabels: appLabels,
          onReview: onReview,
        ),
      ),
    );
  }

  void _handleSources(BuildContext context) {
    final channel = AppScope.of(context).notifications;
    final apps = _appLabels(channel);

    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SourcesScreen(
          session: session,
          currency: settings.primaryCurrency!,
          timeZone: settings.timeZone!,
          channel: channel,
          apps: apps,
          onReview: onReview,
          onStatement: () => _handleStatement(context),
        ),
      ),
    );
  }

  void _handleStatement(BuildContext context) {
    final parser = AppScope.of(context).parser;
    final usualAccount = session.data.entryAccount();

    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => StatementScreen(
          session: session,
          parser: parser,
          timeZone: settings.timeZone!,
          usualAccount: usualAccount,
          onReview: onReview,
          onFeed: onFeed,
        ),
      ),
    );
  }

  /// What is read on this device.
  String _sourcesText(
    BuildContext context,
    List<NotificationSource>? sources, {
    required bool isOff,
  }) {
    final texts = AppLocalizations.of(context);
    if (AppScope.of(context).notifications == null) {
      return texts.sourcesAndroidShort;
    }

    final count = (sources ?? const [])
        .where((source) => source.deviceId == session.deviceId.value)
        .length;

    return count == 0
        ? texts.sourcesNoneShort
        : isOff
        ? texts.sourcesNoAccess
        : texts.sourcesCount(count);
  }

  /// Who owes how much in all. Null: nobody does.
  String? _debtsText(BuildContext context, DebtsData? debts) {
    final texts = AppLocalizations.of(context);
    final sums = [
      for (final (toMe, text) in [
        (true, texts.debtsToMeSum),
        (false, texts.debtsByMeSum),
      ])
        if (debts?.owing(toMe: toMe) case final owing? when owing.isNotEmpty)
          text(
            debtMoneyText(
              context,
              owing
                  .map((one) => one.debt.balance)
                  .reduce((sum, balance) => sum + balance),
            ),
          ),
    ];

    return sums.isEmpty ? null : sums.join(', ');
  }

  /// The module is turned on in the settings, then an invitation is answered.
  /// Null: there is none.
  static String? _settingsText(AppLocalizations texts, List<Pair> pairs) =>
      switch (pairs.where((pair) => pair.isReceived).length) {
        0 => null,
        1 => texts.pairsInvitationOff,
        final count => texts.pairsInvitationsOff(count),
      };

  /// An invitation first: it waits for an answer.
  static String? _pairsText(AppLocalizations texts, List<Pair> pairs) {
    final received = pairs.where((pair) => pair.isReceived).length;
    final active = pairs.where((pair) => pair.status == PairStatus.active);

    return received > 0
        ? texts.pairsWaiting(received)
        : active.isEmpty
        ? null
        : texts.pairsCount(active.length);
  }

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);

    return Section(
      title: texts.more,
      children: [
        AppCard(
          hasRows: true,
          child: StreamBuilder(
            stream: session.data.accounts,
            builder: (context, snapshot) {
              final count = snapshot.data?.length ?? 0;

              return Entry(
                title: texts.accounts,
                text: count == 0 ? null : texts.accountsCount(count),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => AccountsScreen(
                      data: session.data,
                      currency: settings.primaryCurrency!,
                      timeZone: settings.timeZone!,
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        if (settings.hasDebts)
          AppCard(
            hasRows: true,
            child: DebtsDataBuilder(
              data: session.data,
              timeZone: settings.timeZone!,
              builder: (context, debts) => Entry(
                title: texts.debts,
                text: _debtsText(context, debts),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => DebtsScreen(
                      data: session.data,
                      currency: settings.primaryCurrency!,
                      timeZone: settings.timeZone!,
                    ),
                  ),
                ),
              ),
            ),
          ),
        if (settings.hasSecondCurrency)
          AppCard(
            hasRows: true,
            child: StreamBuilder(
              stream: session.data.exchanges,
              builder: (context, exchanges) => Entry(
                title: texts.exchange,
                text: switch (exchanges.data?.firstOrNull) {
                  null => null,
                  final last => texts.exchangeLastOn(
                    dayText(
                      context,
                      last.date,
                      today: dayOf(
                        inTimeZone(session.data.now(), settings.timeZone!),
                      ),
                    ),
                  ),
                },
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => ExchangeFormScreen(
                      data: session.data,
                      timeZone: settings.timeZone!,
                    ),
                  ),
                ),
              ),
            ),
          ),
        if (settings.hasSharedExpenses)
          AppCard(
            hasRows: true,
            child: StreamBuilder(
              stream: session.data.pairs,
              builder: (context, pairs) => Entry(
                title: texts.sharedExpenses,
                text: _pairsText(texts, pairs.data ?? const []),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => PairsScreen(
                      data: session.data,
                      currency: settings.primaryCurrency!,
                      timeZone: settings.timeZone!,
                    ),
                  ),
                ),
              ),
            ),
          ),
        if (settings.hasScenarios)
          AppCard(
            hasRows: true,
            child: StreamBuilder(
              stream: session.data.scenarios,
              builder: (context, scenarios) {
                final count = (scenarios.data ?? const [])
                    .where((scenario) => scenario.isEnabled)
                    .length;

                return Entry(
                  title: texts.scenarios,
                  text: count == 0 ? null : texts.scenariosOn(count),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => ScenariosScreen(
                        data: session.data,
                        currency: settings.primaryCurrency!,
                        timeZone: settings.timeZone!,
                        onFeed: onFeed,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        AppCard(
          hasRows: true,
          child: Column(
            spacing: AppSpace.inline,
            children: [
              StreamBuilder(
                stream: AppScope.of(context).notifications?.accessGranted,
                builder: (_, access) => StreamBuilder(
                  stream: session.data.notificationSources,
                  builder: (context, snapshot) => Entry(
                    title: texts.sources,
                    text: _sourcesText(
                      context,
                      snapshot.data,
                      // Before the first answer nobody knows that it is off.
                      isOff: access.hasError || !(access.data ?? true),
                    ),
                    onTap: () => _handleSources(context),
                  ),
                ),
              ),
              Entry(
                title: texts.statementTitle,
                text: texts.statementEntryText,
                onTap: () => _handleStatement(context),
              ),
              Entry(
                title: texts.templates,
                text: texts.templatesText,
                onTap: () => _handleTemplates(context),
              ),
              StreamBuilder(
                stream: session.data.pairs,
                builder: (context, pairs) => Entry(
                  title: texts.settings,
                  text: settings.hasSharedExpenses
                      ? null
                      : _settingsText(texts, pairs.data ?? const []),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => SettingsScreen(data: session.data),
                    ),
                  ),
                ),
              ),
              StreamBuilder(
                stream: session.devices,
                builder: (context, snapshot) {
                  final count = snapshot.data?.length ?? 0;

                  return Entry(
                    title: texts.devices,
                    text: count == 0 ? null : texts.devicesCount(count),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => DevicesScreen(session: session),
                      ),
                    ),
                  );
                },
              ),
              Entry(
                title: texts.dataTitle,
                text: texts.dataEntryText,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => DataScreen(session: session),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
