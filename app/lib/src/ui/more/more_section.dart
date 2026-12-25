import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../capture/notification_channel.dart';
import '../../local/auth.dart';
import '../../local/settings.dart';
import '../accounts/accounts_screen.dart';
import '../app_card.dart';
import '../app_scope.dart';
import '../auth/devices_screen.dart';
import '../entry.dart';
import '../section.dart';
import '../settings/settings_screen.dart';
import '../templates/templates_screen.dart';
import '../theme.dart';
import 'sign_out_screen.dart';

class MoreSection extends StatelessWidget {
  const MoreSection({
    required this.session,
    required this.settings,
    required this.onReview,
    super.key,
  });

  final Session session;
  final Settings settings;

  /// Opens the "review" queue.
  final VoidCallback onReview;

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

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);

    return Section(
      title: texts.more,
      child: Column(
        spacing: AppSpace.betweenCards,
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
          AppCard(
            hasRows: true,
            child: Column(
              spacing: AppSpace.inline,
              children: [
                Entry(
                  title: texts.templates,
                  text: texts.templatesText,
                  onTap: () => _handleTemplates(context),
                ),
                Entry(
                  title: texts.settings,
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => SettingsScreen(data: session.data),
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
                  title: texts.signOut,
                  text: texts.signOutText,
                  onTap: () => signOut(context),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
