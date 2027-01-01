import 'package:material_ui/material_ui.dart' hide Chip;
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../capture/notification_channel.dart';
import '../../parse/form_rules.dart';
import '../../parse/own_words.dart';
import '../app_card.dart';
import '../app_scope.dart';
import '../chip.dart';
import '../chip_field.dart';
import '../choice_screen.dart';
import '../labeled_field.dart';
import '../theme.dart';
import '../whole_words.dart';
import 'own_word_rows.dart';

/// What the user types in the form of a template.
class TemplateInput {
  TemplateInput(NotificationTemplate template) {
    show(template);
  }

  final package = TextEditingController();
  final before = TextEditingController();
  final after = TextEditingController();
  final holdIf = TextEditingController();
  final skipIf = TextEditingController();

  /// After a change that was not made in these fields.
  void show(NotificationTemplate template) {
    final place = FormRules.readPlace(template.amount, 'amount');

    package.text = template.package;
    before.text = place?.before ?? '';
    after.text = place?.after ?? '';
    holdIf.text = FormRules.readWords(template.holdIf)?.join(', ') ?? '';
    skipIf.text = FormRules.readWords(template.skipIf)?.join(', ') ?? '';
  }

  void dispose() {
    for (final field in [package, before, after, holdIf, skipIf]) {
      field.dispose();
    }
  }
}

/// The fields of a template. A rule that they cannot show stays as it is.
class TemplateFields extends StatelessWidget {
  const TemplateFields({
    required this.input,
    required this.template,
    required this.appLabel,
    required this.words,
    required this.onApp,
    required this.onChanged,
    super.key,
  });

  final TemplateInput input;
  final NotificationTemplate template;

  /// Null when only the package is known.
  final String? appLabel;

  /// The own words that no sample has: it shows its own ones.
  final List<OwnWord> words;
  final ValueChanged<AppInfo> onApp;
  final ValueChanged<NotificationTemplate> onChanged;

  void _change(Map<String, Object?> fields) =>
      onChanged(copyTemplate(template, fields));

  void _handlePlace(String _) {
    final before = input.before.text.trim();
    final after = input.after.text.trim();
    final isBalanceShown = switch (template.balance) {
      null => false,
      final rule => FormRules.readPlace(rule, 'balance') != null,
    };

    _change({
      'amount': FormRules.place('amount', before: before, after: after),
      if (isBalanceShown)
        'balance': FormRules.place('balance', before: before, after: after),
    });
  }

  void _handleWords(String field, String text) => _change({
    field: FormRules.words([
      for (final word in text.split(','))
        if (word.trim().isNotEmpty) word.trim(),
    ]),
  });

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final notifications = AppScope.of(context).notifications;

    Widget field(
      String label,
      TextEditingController controller, {
      required bool isShown,
      required ValueChanged<String> onChanged,
      String? hint,
    }) => isShown
        ? LabeledField(
            label: label,
            controller: controller,
            hint: hint,
            isVerbatim: true,
            onChanged: onChanged,
          )
        : LabeledField.choice(
            label: label,
            value: texts.templateByHand,
            onTap: null,
          );

    final isPlaceShown = FormRules.readPlace(template.amount, 'amount') != null;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpace.betweenFields,
        children: [
          notifications == null
              ? LabeledField(
                  label: texts.templateApp,
                  controller: input.package,
                  hint: texts.templateAppHint,
                  error:
                      template.package.isEmpty ||
                          TemplateValidator.isPackage(template.package)
                      ? null
                      : texts.templateAppWrong,
                  isVerbatim: true,
                  keyboardType: TextInputType.url,
                  onChanged: (text) => _change({'package': text.trim()}),
                )
              : LabeledField.choice(
                  label: texts.templateApp,
                  value: template.package.isEmpty
                      ? texts.choose
                      : appLabel ?? template.package,
                  onTap: () => _handleApp(context, notifications),
                ),
          field(
            texts.templateBefore,
            input.before,
            isShown: isPlaceShown,
            onChanged: _handlePlace,
          ),
          if (isPlaceShown)
            field(
              texts.templateAfter,
              input.after,
              isShown: true,
              hint: texts.templatePlaceHint,
              onChanged: _handlePlace,
            ),
          ChipField(
            label: texts.templateWhichBalance,
            chips: [
              for (final (kind, label) in [
                (BalanceKind.available, texts.balanceKindAvailable),
                (BalanceKind.posted, texts.balanceKindPosted),
              ])
                Chip(
                  label: label,
                  isSelected: kind == template.balanceKind,
                  onTap: () => _change({'balanceKind': kind.name}),
                ),
            ],
          ),
          for (final (name, label, controller, rule) in [
            ('holdIf', texts.templateHoldIf, input.holdIf, template.holdIf),
            ('skipIf', texts.templateSkipIf, input.skipIf, template.skipIf),
          ])
            field(
              label,
              controller,
              isShown: FormRules.readWords(rule) != null,
              hint: texts.templateWordsHint,
              onChanged: (text) => _handleWords(name, text),
            ),
          if (words.isNotEmpty)
            _Note(
              title: texts.wordsOwn,
              text: texts.wordsOwnText,
              action: OwnWordRows(words: words, onRemove: _handleRemove),
            ),
          if (template.merchantInAnyCase)
            _Note(
              title: texts.shopAny,
              text: texts.shopAnyText,
              action: TextButton(
                onPressed: () => _change({'merchantInAnyCase': false}),
                child: Text(texts.shopAnyUndo),
              ),
            ),
        ],
      ),
    );
  }

  void _handleRemove(String word) => onChanged(OwnWords.remove(template, word));

  Future<void> _handleApp(
    BuildContext context,
    NotificationChannel notifications,
  ) async {
    final navigator = Navigator.of(context);
    final texts = AppLocalizations.of(context);
    final labels = {
      for (final AppInfo(:package, :appLabel) in await notifications.listApps())
        package: appLabel,
    };
    if (!navigator.mounted) return;

    final chosen = await navigator.push(
      MaterialPageRoute<String>(
        builder: (_) => ChoiceScreen(
          title: texts.templateApp,
          values: [...labels.keys],
          selected: template.package,
          labelOf: (package) => labels[package]!,
        ),
      ),
    );

    if (chosen != null) {
      onApp(AppInfo(package: chosen, appLabel: labels[chosen]!));
    }
  }
}

/// What the user has allowed, and how to take it back.
class _Note extends StatelessWidget {
  const _Note({required this.title, required this.text, required this.action});

  final String title;
  final String text;
  final Widget action;

  @override
  Widget build(BuildContext context) {
    final ThemeData(:colorScheme, :textTheme) = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        WholeWords(title, style: textTheme.titleMedium!),
        Text(
          text,
          style: textTheme.bodySmall?.copyWith(
            color: colorScheme.onSurfaceVariant,
          ),
        ),
        action,
      ],
    );
  }
}
