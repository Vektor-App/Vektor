import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/auth.dart';
import '../../local/settings.dart';
import '../accounts/accounts_screen.dart';
import '../app_card.dart';
import '../auth/devices_screen.dart';
import '../entry.dart';
import '../section.dart';
import '../settings/settings_screen.dart';
import '../theme.dart';
import 'sign_out_screen.dart';

class MoreSection extends StatelessWidget {
  const MoreSection({required this.session, required this.settings, super.key});

  final Session session;
  final Settings settings;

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
