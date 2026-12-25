import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/account.dart';
import '../../local/auth.dart';
import '../../local/template_row.dart';
import '../app_card.dart';
import '../app_scope.dart';
import '../empty_state.dart';
import '../entry.dart';
import '../screen_layout.dart';
import '../theme.dart';
import 'import_screen.dart';
import 'open_template.dart';
import 'sample_screen.dart';
import 'saved_notifications.dart';

/// The templates of the user (UC-17).
class TemplatesScreen extends StatelessWidget {
  const TemplatesScreen({
    required this.session,
    required this.currency,
    required this.appLabels,
    required this.onReview,
    super.key,
  });

  final Session session;

  /// Of the accounts.
  final Currency currency;

  /// Of the apps of this phone, by the package.
  final Future<Map<String, String>> appLabels;

  /// Opens the "review" queue.
  final VoidCallback onReview;

  @override
  Widget build(BuildContext context) {
    final data = session.data;

    return StreamBuilder(
      stream: data.templates,
      builder: (_, templates) => StreamBuilder(
        stream: data.notificationSources,
        builder: (_, sources) => StreamBuilder(
          stream: data.allAccounts,
          builder: (_, accounts) => FutureBuilder(
            future: appLabels,
            builder: (_, labels) => StreamBuilder(
              stream: data.engine.status,
              builder: (context, status) {
                final list = templates.data;
                final apps = sources.data;
                final names = accounts.data;

                return list == null ||
                        apps == null ||
                        names == null ||
                        !data.isLoaded && list.isEmpty
                    ? ScreenLayout(
                        header: BackHeader(
                          title: AppLocalizations.of(context).templates,
                        ),
                        children: [
                          AppCard(
                            child: Text(
                              AppLocalizations.of(context).devicesLoading,
                            ),
                          ),
                        ],
                      )
                    : _build(
                        context,
                        list,
                        apps,
                        names,
                        labels.data ?? const {},
                        isOffline: status.data?.online == false,
                      );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _build(
    BuildContext context,
    List<SavedTemplate> templates,
    List<NotificationSource> sources,
    List<Account> accounts,
    Map<String, String> labels, {
    required bool isOffline,
  }) {
    final texts = AppLocalizations.of(context);

    /// This device first: on another one the app can have another name.
    NotificationSource? sourceOf(String id) {
      final own = sources.where((source) => source.templateId == id);

      return own
              .where((source) => source.deviceId == session.deviceId.value)
              .firstOrNull ??
          own.firstOrNull;
    }

    String labelOfApp(String package) =>
        sources
            .where(
              (source) =>
                  source.package == package &&
                  source.deviceId == session.deviceId.value,
            )
            .firstOrNull
            ?.appLabel ??
        labels[package] ??
        package;

    String? labelOf(SavedTemplate saved) =>
        sourceOf(saved.id)?.appLabel ?? labels[saved.template.package];

    return ScreenLayout(
      header: BackHeader(
        title: texts.templates,
        subtitle: templates.isEmpty ? null : texts.templatesSame,
      ),
      actions: [
        if (isOffline) ButtonNote(texts.templatesOffline),
        MainButton(
          label: texts.templateNew,
          onPressed: isOffline ? null : () => _handleNew(context, labelOfApp),
        ),
        SecondaryButton(
          label: texts.templateImport,
          onPressed: isOffline ? null : () => _handleImport(context),
        ),
      ],
      children: [
        if (templates.isEmpty)
          EmptyState(title: texts.templatesNone, text: texts.templatesNoneText)
        else
          AppCard(
            hasRows: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSpace.inline,
              children: [
                for (final saved in templates)
                  Entry(
                    title: labelOf(saved) ?? saved.template.package,
                    text:
                        accounts
                            .where(
                              (account) =>
                                  account.id == sourceOf(saved.id)?.accountId,
                            )
                            .firstOrNull
                            ?.name ??
                        texts.templateNoAccount,
                    onTap: () => _handleOpen(context, saved, labelOf(saved)),
                  ),
              ],
            ),
          ),
      ],
    );
  }

  void _handleOpen(
    BuildContext context,
    SavedTemplate saved,
    String? appLabel,
  ) => openTemplate(
    context,
    session: session,
    currency: currency,
    saved: saved,
    appLabel: appLabel,
    onReview: onReview,
  );

  void _handleNew(
    BuildContext context,
    String Function(String package) labelOf,
  ) {
    final texts = AppLocalizations.of(context);
    final saved = savedTexts(session.data);

    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SampleScreen(
          title: texts.sampleTitle,
          text: texts.sampleText,
          saved: saved,
          labelOf: labelOf,
          onUse: (context, sample, package) async {
            final route = await draftRoute(
              context,
              session: session,
              currency: currency,
              sample: sample,
              package: package,
              appLabel: package == null ? null : labelOf(package),
              onReview: onReview,
            );

            if (context.mounted && route != null) {
              Navigator.of(context).pushReplacement(route);
            }
          },
        ),
      ),
    );
  }

  Future<void> _handleImport(BuildContext context) async {
    final navigator = Navigator.of(context);
    final AppScope(:files, :notifications) = AppScope.of(context);
    final file = await pickTemplate(files, notifications);
    if (file == null || !navigator.mounted) return;

    await navigator.push(
      MaterialPageRoute<void>(
        builder: (_) => ImportScreen(
          data: session.data,
          device: session.deviceId,
          file: file,
        ),
      ),
    );
  }
}
