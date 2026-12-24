import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/auth.dart';
import '../app_card.dart';
import '../auth/devices_screen.dart';
import '../section.dart';
import '../theme.dart';
import 'sign_out_screen.dart';

class MoreSection extends StatelessWidget {
  const MoreSection({required this.session, super.key});

  final Session session;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);

    return Section(
      title: texts.more,
      child: AppCard(
        child: Column(
          spacing: AppSpace.inline,
          children: [
            StreamBuilder(
              stream: session.devices,
              builder: (context, snapshot) {
                final count = snapshot.data?.length ?? 0;

                return _Entry(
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
            _Entry(
              title: texts.signOut,
              text: texts.signOutText,
              onTap: () => signOut(context),
            ),
          ],
        ),
      ),
    );
  }
}

class _Entry extends StatelessWidget {
  const _Entry({required this.title, required this.text, required this.onTap});

  final String title;
  final String? text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ThemeData(:colorScheme, :textTheme) = Theme.of(context);

    return MergeSemantics(
      child: Semantics(
        button: true,
        child: InkWell(
          onTap: onTap,
          borderRadius: const BorderRadius.all(AppRadius.inner),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: AppSize.touchTarget),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: textTheme.bodyLarge),
                      if (text case final text?)
                        Text(
                          text,
                          style: textTheme.bodySmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right_rounded),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
