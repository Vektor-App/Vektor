import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../capture/notification_channel.dart';
import '../../local/account.dart';
import '../../local/auth.dart';
import '../../local/template_row.dart';
import '../../local/user_data.dart';
import '../app_card.dart';
import '../command_form.dart';
import '../control.dart';
import '../done_message.dart';
import '../labeled_field.dart';
import '../screen_layout.dart';
import '../theme.dart';
import '../tone.dart';
import '../warning_block.dart';
import '../whole_words.dart';
import 'source_fields.dart';

/// Which apps are read on this phone, and for which accounts. Those that are
/// read already are not in the list. Closes with true.
class ChooseAppsStep extends StatefulWidget {
  const ChooseAppsStep({
    required this.session,
    required this.currency,
    required this.channel,
    required this.isGranted,
    required this.isSetup,
    required this.header,
    super.key,
  });

  final Session session;

  /// The primary one.
  final Currency currency;
  final NotificationChannel channel;

  /// Android lets this app read notifications.
  final bool isGranted;

  /// The setup of the account ends here.
  final bool isSetup;
  final Widget Function(bool isRunning) header;

  @override
  State<ChooseAppsStep> createState() => _ChooseAppsStepState();
}

/// What the user has set for an app. Null: not touched.
typedef _Choice = ({AppInfo app, String? accountId, ({String? id})? template});

class _ChooseAppsStepState extends State<ChooseAppsStep> {
  final _search = TextEditingController();

  /// In the order of the choice.
  final _chosen = <String, _Choice>{};
  late var _apps = widget.channel.watchApps();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _handleApp(AppInfo app) => setState(() {
    if (_chosen.remove(app.package) == null) {
      _chosen[app.package] = (app: app, accountId: null, template: null);
    }
  });

  UpdateSettings _endOfSetup(CommandId id) =>
      UpdateSettings(id, setupStep: SetupStep.done);

  /// One after another. When one fails, the next try sends all of them again:
  /// that changes nothing in those that were saved.
  Future<void> _handleSend(List<SaveNotificationSource> sources) async {
    final data = widget.session.data;

    for (final source in sources) {
      await data.submit(source);
    }

    if (widget.isSetup) {
      await data.submit(_endOfSetup(data.newCommandId()));
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = widget.session.data;

    return StreamBuilder(
      stream: _apps,
      builder: (_, apps) => StreamBuilder(
        stream: data.accounts,
        builder: (_, accounts) => StreamBuilder(
          stream: data.templates,
          builder: (_, templates) => StreamBuilder(
            stream: data.notificationSources,
            builder: (context, sources) {
              final texts = AppLocalizations.of(context);

              if (apps.connectionState != ConnectionState.waiting &&
                  apps.hasError) {
                return _buildForm(
                  context,
                  mainAction: (
                    label: texts.tryAgain,
                    onPressed: () => setState(() {
                      _apps = widget.channel.watchApps();
                    }),
                  ),
                  children: [
                    WarningBlock(
                      tone: Tone.bad,
                      title: texts.connectAppsFailed,
                    ),
                  ],
                );
              }

              if ((apps.data, accounts.data, templates.data, sources.data)
                  case (
                    final apps?,
                    final accounts?,
                    final templates?,
                    final sources?,
                  )) {
                return _buildChoice(
                  context,
                  apps,
                  accounts,
                  templates,
                  sources,
                );
              }

              return _buildForm(
                context,
                children: [AppCard(child: Text(texts.devicesLoading))],
              );
            },
          ),
        ),
      ),
    );
  }

  /// The same form also before there is a choice: a try to leave it goes on when
  /// the list comes.
  Widget _buildForm(
    BuildContext context, {
    required List<Widget> children,
    ({
      Command Function(CommandId id)? command,
      String? missing,
      String label,
      Future<void> Function() send,
    })?
    choice,
    ({String label, VoidCallback onPressed})? mainAction,
  }) {
    final texts = AppLocalizations.of(context);
    final data = widget.session.data;

    return CommandForm(
      data: data,
      command: choice == null ? _endOfSetup : choice.command,
      send: (command) => choice == null || command is UpdateSettings
          ? data.submit(command)
          : choice.send(),
      missing: choice?.missing,
      header: widget.header,
      label: choice?.label,
      runningLabel: texts.saving,
      mainAction: mainAction,
      isLong: true,
      onDone: () => closeWith(
        context,
        widget.isGranted
            ? texts.sourcesCount(_chosen.length)
            : texts.sourcesSavedNoAccess,
        true,
      ),
      others: [
        if (widget.isSetup)
          (
            label: texts.setupNotificationsSkip,
            command: _endOfSetup,
            isFilled: false,
          ),
      ],
      onOtherDone: () => Navigator.of(context).pop(),
      secondary: widget.isSetup
          ? null
          : ({required mayBeApplied}) => TextButton(
              onPressed: mayBeApplied
                  ? null
                  : () => Navigator.of(context).pop(),
              child: Text(texts.connectNotNow),
            ),
      builder: (_, _) => children,
    );
  }

  Widget _buildChoice(
    BuildContext context,
    List<AppInfo> apps,
    List<Account> accounts,
    List<SavedTemplate> templates,
    List<NotificationSource> sources,
  ) {
    final texts = AppLocalizations.of(context);
    final ChooseAppsStep(:session, :currency) = widget;
    final own = {
      for (final source in sources)
        if (source.deviceId == session.deviceId.value) source.package,
    };
    List<SavedTemplate> templatesOf(AppInfo app) => [
      for (final saved in templates)
        if (saved.template.package == app.package) saved,
    ];

    /// The only account needs no choice.
    String? accountOf(_Choice choice) =>
        accounts.length == 1 ? accounts.single.id : choice.accountId;
    String? templateOf(_Choice choice) => switch (choice.template) {
      null => templatesOf(choice.app).firstOrNull?.id,
      (:final id) => id,
    };

    final search = _search.text.trim().toLowerCase();
    final packages = {for (final app in apps) app.package};
    final shown = [
      // One that is gone from the phone meanwhile can still be unchosen.
      for (final (:app, accountId: _, template: _) in _chosen.values)
        if (!packages.contains(app.package)) app,
      for (final app in apps)
        // One that is being saved stays where it is.
        if (_chosen.containsKey(app.package) ||
            !own.contains(app.package) &&
                app.appLabel.toLowerCase().contains(search))
          app,
    ];
    final unbound = _chosen.values
        .where((choice) => accountOf(choice) == null)
        .firstOrNull;
    final missing = _chosen.isEmpty
        ? texts.connectChooseNone
        : unbound != null
        ? texts.connectAccountOf(unbound.app.appLabel)
        : null;
    SaveNotificationSource save(CommandId id, _Choice choice) =>
        SaveNotificationSource(
          id,
          package: choice.app.package,
          appLabel: choice.app.appLabel,
          templateId: templateOf(choice),
          accountId: accountOf(choice),
          silenceDays: defaultSilenceDays,
          warningHidden: false,
        );

    return _buildForm(
      context,
      choice: (
        command: missing != null
            ? null
            : (id) => save(id, _chosen.values.first),
        missing: missing,
        label: _chosen.isEmpty
            ? texts.continueAction
            : texts.connectReadApps(_chosen.length),
        send: () => _handleSend([
          for (final choice in _chosen.values)
            save(session.data.newCommandId(), choice),
        ]),
      ),
      children: [
        AppCard(
          child: LabeledField(
            label: texts.search,
            controller: _search,
            hint: texts.connectAppMissing,
            isVerbatim: true,
            textInputAction: TextInputAction.done,
            onChanged: (_) => setState(() {}),
          ),
        ),

        // One that is being saved is in the list already.
        if (own.difference(_chosen.keys.toSet()).isEmpty)
          ButtonNote(texts.connectAsks),

        if (shown.isEmpty)
          Text(texts.searchNothing)
        else
          AppCard(
            hasRows: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSpace.inline,
              children: [
                for (final app in shown) ...[
                  _AppRow(
                    label: app.appLabel,
                    isChosen: _chosen.containsKey(app.package),
                    onTap: () => _handleApp(app),
                  ),

                  if (_chosen[app.package] case final choice?)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                        AppCard.rowPadding,
                        0,
                        AppCard.rowPadding,
                        AppSpace.betweenCards,
                      ),
                      child: SourceFields(
                        data: session.data,
                        currency: currency,
                        accounts: accounts,
                        accountId: accountOf(choice),
                        onAccount: (id) => setState(
                          () => _chosen[app.package] = (
                            app: app,
                            accountId: id,
                            template: choice.template,
                          ),
                        ),
                        templates: templatesOf(app),
                        templateId: templateOf(choice),
                        onTemplate: (id) => setState(
                          () => _chosen[app.package] = (
                            app: app,
                            accountId: choice.accountId,
                            template: (id: id),
                          ),
                        ),
                      ),
                    ),
                ],
              ],
            ),
          ),
      ],
    );
  }
}

class _AppRow extends StatelessWidget {
  const _AppRow({
    required this.label,
    required this.isChosen,
    required this.onTap,
  });

  final String label;
  final bool isChosen;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    checked: isChosen,
    child: Control(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(
        horizontal: AppCard.rowPadding,
        vertical: AppSpace.inline,
      ),
      child: Row(
        spacing: AppSpace.betweenCards,
        children: [
          Icon(
            isChosen
                ? Icons.check_box_rounded
                : Icons.check_box_outline_blank_rounded,
            color: isChosen
                ? Theme.of(context).colorScheme.primary
                : Theme.of(context).colorScheme.onSurfaceVariant,
          ),

          Expanded(
            child: WholeWords(
              label,
              style: Theme.of(context).textTheme.bodyLarge!,
            ),
          ),
        ],
      ),
    ),
  );
}
