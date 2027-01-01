import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/account.dart';
import '../../local/template_row.dart';
import '../../local/user_data.dart';
import '../accounts/account_form_screen.dart';
import '../choice_screen.dart';
import '../entry/entry_builder.dart';
import '../labeled_field.dart';
import '../screen_layout.dart';
import '../theme.dart';
import '../tone.dart';
import '../warning_block.dart';

const _silenceDays = [1, 2, 3, 5, 7, 14, 30];

/// Which account an app is about and how its notifications are read (UC-12).
class SourceFields extends StatelessWidget {
  const SourceFields({
    required this.data,
    required this.currency,
    required this.accounts,
    required this.accountId,
    required this.onAccount,
    required this.templates,
    required this.templateId,
    required this.onTemplate,
    this.silenceDays,
    this.onSilenceDays,
    super.key,
  });

  final UserData data;

  /// The primary one.
  final Currency currency;
  final List<Account> accounts;

  /// Null: not chosen yet.
  final String? accountId;
  final ValueChanged<String> onAccount;

  /// Of the app.
  final List<SavedTemplate> templates;

  /// Null: without one.
  final String? templateId;
  final ValueChanged<String?> onTemplate;

  /// Null: it is not asked here.
  final int? silenceDays;
  final ValueChanged<int>? onSilenceDays;

  void _handleAdd(BuildContext context) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => AccountFormScreen(data: data, currency: currency),
    ),
  );

  Future<void> _handleTemplate(BuildContext context) async {
    final texts = AppLocalizations.of(context);
    final chosen = await Navigator.of(context).push(
      MaterialPageRoute<String>(
        builder: (_) => ChoiceScreen(
          title: texts.sourceTemplate,
          // The empty one: without a template.
          values: ['', for (final saved in templates) saved.id],
          selected: templateId ?? '',
          labelOf: (id) => _labelOf(texts, id),
        ),
      ),
    );

    if (chosen != null && context.mounted) {
      onTemplate(chosen.isEmpty ? null : chosen);
    }
  }

  Future<void> _handleSilenceDays(BuildContext context, int selected) async {
    final texts = AppLocalizations.of(context);
    final chosen = await Navigator.of(context).push(
      MaterialPageRoute<String>(
        builder: (_) => ChoiceScreen(
          title: texts.sourceSilenceDays,
          values: [
            for (final days in {..._silenceDays, selected}.toList()..sort())
              '$days',
          ],
          selected: '$selected',
          labelOf: (days) => texts.sourceDays(int.parse(days)),
          hasSearch: false,
        ),
      ),
    );

    if (chosen != null && context.mounted) onSilenceDays!(int.parse(chosen));
  }

  /// A template has no name of its own.
  String _labelOf(AppLocalizations texts, String? id) {
    final index = templates.indexWhere((saved) => saved.id == id);

    return index < 0
        ? texts.sourceTemplateNone
        : templates.length == 1
        ? texts.sourceTemplateSame
        : texts.sourceTemplateNumber(index + 1);
  }

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final account = accounts
        .where((account) => account.id == accountId)
        .firstOrNull;
    final hasTemplate = templates.any((saved) => saved.id == templateId);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpace.betweenFields,
      children: [
        if (accounts.isEmpty)
          SecondaryButton(
            label: texts.addAccount,
            onPressed: () => _handleAdd(context),
          )
        else
          AccountField(
            label: texts.sourceAccount,
            accounts: accounts,
            value: account,
            onChanged: (account) => onAccount(account.id),
          ),

        if (accountId != null && account == null)
          _HiddenAccount(data: data, accountId: accountId!),

        LabeledField.choice(
          label: texts.sourceTemplate,
          value: _labelOf(texts, templateId),
          hint: hasTemplate ? null : texts.sourceTemplateNoneText,
          onTap: templates.isEmpty ? null : () => _handleTemplate(context),
        ),

        if (silenceDays case final days?)
          LabeledField.choice(
            label: texts.sourceSilenceDays,
            value: texts.sourceDays(days),
            onTap: () => _handleSilenceDays(context, days),
          ),
      ],
    );
  }
}

/// The account is in the second currency, and that module is off: it is not among
/// the others, but the app is still read for it (UC-21).
class _HiddenAccount extends StatelessWidget {
  const _HiddenAccount({required this.data, required this.accountId});

  final UserData data;
  final String accountId;

  @override
  Widget build(BuildContext context) => StreamBuilder(
    stream: data.everyAccount,
    builder: (context, accounts) {
      final isHidden =
          accounts.data?.any(
            (account) =>
                account.id == accountId &&
                !account.isPrimary &&
                !account.isArchived,
          ) ??
          false;

      return !isHidden
          ? const SizedBox.shrink()
          : WarningBlock(
              tone: Tone.info,
              title: AppLocalizations.of(context).sourceAccountHidden,
            );
    },
  );
}
