import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../capture/notification_channel.dart';
import '../../import/file_access.dart';
import '../../local/account.dart';
import '../../local/template_row.dart';
import '../../local/user_data.dart';
import '../app_card.dart';
import '../app_scope.dart';
import '../card_columns.dart';
import '../choice_screen.dart';
import '../command_form.dart';
import '../done_message.dart';
import '../labeled_field.dart';
import '../leave_form_screen.dart';
import '../screen_layout.dart';
import '../theme.dart';
import '../tone.dart';
import '../warning_block.dart';

/// The template is null when the file has none that this version can read.
typedef TemplateFile = ({
  String name,
  Template? template,

  /// Of its app, if it is on this phone.
  String? appLabel,
});

/// Null when the user has chosen no file.
Future<TemplateFile?> pickTemplate(
  FileAccess files,
  NotificationChannel? notifications,
) async {
  var name = '';

  try {
    final file = await files.pick(const ['json']);
    if (file == null) return null;

    name = file.name;
    final template = TemplateExport.fromPortable(
      utf8.decode(await file.read(maxBytes: maxTemplateBytes)),
    );
    if (template is! NotificationTemplate) {
      return (name: name, template: template, appLabel: null);
    }

    final apps = await notifications?.listApps() ?? const <AppInfo>[];

    return (
      name: name,
      template: template,
      appLabel: apps
          .where((app) => app.package == template.package)
          .firstOrNull
          ?.appLabel,
    );
  } on Exception {
    return (name: name, template: null, appLabel: null);
  }
}

/// Adds a template from a file (UC-17): one for notifications for an account of
/// the user, one for statements after it has been tried on a file.
class ImportScreen extends StatefulWidget {
  const ImportScreen({
    required this.data,
    required this.device,
    required this.file,
    required this.formOf,
    super.key,
  });

  final UserData data;

  /// This one.
  final DeviceId device;
  final TemplateFile file;
  final Widget Function(StatementTemplate template) formOf;

  @override
  State<ImportScreen> createState() => _ImportScreenState();
}

class _ImportScreenState extends State<ImportScreen> {
  late var _file = widget.file;
  String? _accountId;

  /// From the first try on, the new one can be in the list too.
  var _isTried = false;

  Future<void> _handleAnother() async {
    final AppScope(:files, :notifications) = AppScope.of(context);
    final file = await pickTemplate(files, notifications);

    if (file != null && mounted) setState(() => _file = file);
  }

  Future<void> _handleAccount(List<Account> accounts, String? selected) async {
    final names = {for (final account in accounts) account.id: account.name};
    final chosen = await Navigator.of(context).push(
      MaterialPageRoute<String>(
        builder: (context) => ChoiceScreen(
          title: AppLocalizations.of(context).templateImportAccount,
          values: [...names.keys],
          selected: selected,
          labelOf: (id) => names[id]!,
        ),
      ),
    );

    if (chosen != null && mounted) setState(() => _accountId = chosen);
  }

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final (:name, :template, :appLabel) = _file;

    if (template is StatementTemplate) return widget.formOf(template);

    if (template is! NotificationTemplate) {
      return ScreenLayout(
        header: BackHeader(
          title: texts.templateImportTitle,
          subtitle: name.isEmpty ? null : name,
        ),
        actions: [
          MainButton(
            label: texts.templateImportAgain,
            onPressed: _handleAnother,
          ),
        ],
        children: [
          WarningBlock(
            tone: Tone.bad,
            title: texts.templateImportBad,
            text: texts.templateImportBadText,
          ),
        ],
      );
    }

    return StreamBuilder(
      stream: widget.data.accounts,
      builder: (_, accounts) => StreamBuilder(
        stream: widget.data.templates,
        builder: (context, templates) => _buildForm(
          context,
          name,
          template,
          appLabel ?? template.package,
          _read(accounts.data),
          _read(templates.data),
        ),
      ),
    );
  }

  /// After an update of the app they come with the next sync.
  List<T>? _read<T>(List<T>? rows) =>
      widget.data.isLoaded || (rows ?? []).isNotEmpty ? rows : null;

  /// The [accounts] and the [templates] are null until they are read.
  Widget _buildForm(
    BuildContext context,
    String name,
    NotificationTemplate template,
    String appLabel,
    List<Account>? accounts,
    List<SavedTemplate>? templates,
  ) {
    final texts = AppLocalizations.of(context);
    final ImportScreen(:data, :device) = widget;
    final account =
        accounts?.where((account) => account.id == _accountId).firstOrNull ??
        (accounts?.length == 1 ? accounts!.single : null);
    final isRead = accounts != null && templates != null;
    final isThere =
        templates?.any((other) => other.template.package == template.package) ??
        false;

    return CommandForm(
      data: data,
      command: !isRead || account == null
          ? null
          : (id) => SaveTemplate(id, template: template),
      missing: !isRead
          ? texts.devicesLoading
          : account != null
          ? null
          : accounts.isEmpty
          ? texts.templateImportNoAccounts
          : texts.templateImportAccountMissing,
      send: (command) => data.importTemplate(
        command as SaveTemplate,
        appLabel: appLabel,
        accountId: account!.id,
        device: device,
      ),
      header: (_) => BackHeader(
        title: texts.templateImportTitle,
        subtitle: name,
        onBack: () => Navigator.of(context).maybePop(),
      ),
      label: texts.templateImportAdd,
      runningLabel: texts.saving,
      unconfirmedText: texts.splitUnconfirmed,
      unconfirmedLeave: (_) => LeaveFormScreen(
        warning: texts.templateLeave,
        text: texts.accountLeaveWarningText,
      ),
      // Another account can come before the next try.
      onSubmit: () {
        _isTried = true;
        _accountId = account?.id;
      },
      onDone: () => closeWith(context, texts.templateImported),
      builder: (_, _) => [
        CardGroup(
          children: [
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: AppSpace.betweenFields,
                children: [
                  Text(
                    appLabel,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  Text(texts.templateImportText),
                  if (accounts != null && accounts.isNotEmpty)
                    LabeledField.choice(
                      label: texts.templateImportAccount,
                      value: account?.name ?? texts.choose,
                      onTap: () => _handleAccount(accounts, account?.id),
                    ),
                ],
              ),
            ),
            if (isThere && !_isTried)
              WarningBlock(
                tone: Tone.warn,
                title: texts.templateImportThere,
                text: texts.templateImportThereText,
              ),
          ],
        ),
        WarningBlock(
          tone: Tone.info,
          title: texts.templateImportTry,
          text: texts.templateImportTryText,
        ),
      ],
    );
  }
}
