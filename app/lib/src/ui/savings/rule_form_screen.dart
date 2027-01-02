import 'package:material_ui/material_ui.dart' hide Chip;
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/account.dart';
import '../../local/transfer_rule.dart';
import '../../local/user_data.dart';
import '../amount_field.dart';
import '../app_card.dart';
import '../card_columns.dart';
import '../chip.dart';
import '../chip_field.dart';
import '../choice_screen.dart';
import '../command_form.dart';
import '../done_message.dart';
import '../entry/entry_builder.dart';
import '../feed/feed_builder.dart';
import '../labeled_field.dart';
import '../leave_form_screen.dart';
import '../money_text.dart';
import '../screen_layout.dart';
import '../sun_block.dart';
import '../theme.dart';
import '../tone.dart';
import '../warning_block.dart';
import 'delete_rule_screen.dart';
import 'rule_text.dart';
import 'savings_form.dart';
import 'savings_text.dart';

/// A new transfer rule, or another content of the [rule].
class RuleFormScreen extends StatefulWidget {
  const RuleFormScreen({
    required this.data,
    required this.currency,
    required this.timeZone,
    required this.rule,
    required this.toId,
    super.key,
  });

  final UserData data;

  /// The primary one.
  final Currency currency;

  /// Of the user.
  final String timeZone;

  /// Null for a new one.
  final TransferRule? rule;

  /// The account that a new one starts with.
  final String? toId;

  @override
  State<RuleFormScreen> createState() => _RuleFormScreenState();
}

class _RuleFormScreenState extends State<RuleFormScreen> {
  late final _amount = TextEditingController(
    text: switch (widget.rule) {
      null => '',
      final rule => moneyInputText(context, Money(rule.minor, widget.currency)),
    },
  );
  late var _toId = widget.rule?.toAccountId ?? widget.toId;
  late var _fromId = widget.rule?.fromAccountId;
  late var _target = widget.rule?.target;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  void _handleChange() => setState(() {});

  Future<void> _handleDelete(
    TransferRule rule,
    String name,
    String route,
  ) async {
    final navigator = Navigator.of(context);
    final isDeleted = await navigator.push(
      MaterialPageRoute<bool>(
        builder: (_) => DeleteRuleScreen(
          data: widget.data,
          currency: widget.currency,
          rule: rule,
          name: name,
          route: route,
        ),
      ),
    );

    if (isDeleted == true && mounted) navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final RuleFormScreen(:data, :timeZone, :rule) = widget;
    final texts = AppLocalizations.of(context);

    return StreamBuilder(
      stream: data.planItems,
      builder: (_, items) => StreamBuilder(
        stream: data.transferRules,
        builder: (_, rules) => SavingsFormBuilder(
          data: data,
          timeZone: timeZone,
          title: rule == null ? texts.ruleNew : texts.ruleTitle,
          accountId: _toId,
          builder: (context, shown, to) => _buildForm(
            context,
            shown,
            to,
            items.data ?? const [],
            rules.data ?? const [],
          ),
        ),
      ),
    );
  }

  Widget _buildForm(
    BuildContext context,
    FeedData shown,
    Account to,
    List<PlanItem> items,
    List<TransferRule> rules,
  ) {
    final texts = AppLocalizations.of(context);
    final RuleFormScreen(:data, :currency, :rule) = widget;
    final accounts = shown.planAccounts;
    final amount = AmountField.parse(_amount.text, currency);
    // Another account in its place would send the transfers elsewhere.
    final isToGone = rule != null && to.id != _toId;
    final pots = [
      if (!isToGone)
        for (final view in shown.feed?.savings ?? const <SavingsView>[])
          if (view.accountId == to.id) view.target,
    ];
    final target = pots.contains(_target)
        ? _target
        : rule == null && pots.length == 1
        ? pots.single
        : null;
    final fromError = _fromId == null
        ? null
        : _fromId == to.id
        ? texts.entrySameAccount
        : accounts.every((account) => account.id != _fromId)
        ? texts.entryAccountGone
        : null;
    final others = [
      for (final other in rules)
        if (other.id != rule?.id &&
            other.minor == amount?.minor &&
            other.toAccountId == to.id &&
            // The same new one again changes nothing, as after a lost answer.
            (rule != null || other.target != target))
          other,
    ];
    final taken = others
        .where((other) => other.fromAccountId == _fromId)
        .firstOrNull;
    final similar = others
        .where(
          (other) =>
              other.target != target &&
              (other.fromAccountId == null) != (_fromId == null),
        )
        .firstOrNull;
    final idle = rule == null ? null : ruleIdleText(texts, rule, shown);
    final missing = amount == null || amount.minor == 0
        ? texts.ruleAmountMissing
        : isToGone
        ? texts.entryAccountGone
        : fromError ??
              (pots.isEmpty
                  ? texts.ruleNoPots
                  : target == null
                  ? texts.ruleTargetMissing
                  : taken != null
                  ? texts.ruleTaken(targetName(texts, items, taken.target))
                  : rule != null &&
                        rule.minor == amount.minor &&
                        rule.toAccountId == to.id &&
                        rule.fromAccountId == _fromId &&
                        rule.target == target
                  ? texts.planUnchanged
                  : null);

    return CommandForm(
      data: data,
      command: missing != null
          ? null
          : (id) => SaveTransferRule(
              id,
              ruleId: rule?.id,
              toAccountId: to.id,
              fromAccountId: _fromId,
              amount: amount!,
              target: target!,
            ),
      missing: missing,
      header: (_) => BackHeader(
        onBack: () => Navigator.of(context).maybePop(),
        title: rule == null ? texts.ruleNew : texts.ruleTitle,
      ),
      label: rule == null ? texts.ruleAdd : texts.save,
      runningLabel: texts.saving,
      staysAboveKeyboard: true,
      fieldErrors: {
        'amount': texts.ruleAmountTaken,
        'toAccountId': texts.entryAccountGone,
        'fromAccountId': texts.entryAccountGone,
      },
      unconfirmedText: rule == null ? texts.planUnconfirmed : null,
      unconfirmedLeave: rule == null
          ? (_) => LeaveFormScreen(
              warning: texts.ruleLeaveWarning,
              text: texts.accountLeaveWarningText,
            )
          : null,
      finalRefusal: (error) => error.code == DomainErrorCode.notFound
          ? Semantics(
              liveRegion: true,
              child: WarningBlock(
                tone: Tone.bad,
                title: texts.ruleGone,
                text: texts.ruleGoneText,
              ),
            )
          : null,
      onDone: () => closeWith(context, texts.ruleSaved),
      secondary: rule == null
          ? null
          : ({required mayBeApplied}) => TextButton(
              onPressed: mayBeApplied
                  ? null
                  : () => _handleDelete(
                      rule,
                      targetName(texts, items, rule.target),
                      ruleRouteText(texts, accounts, rule),
                    ),
              style: controlStyle(
                Theme.of(context).colorScheme,
                content: Theme.of(context).colorScheme.error,
              ),
              child: Text(texts.ruleDelete),
            ),
      builder: (errorOf, submit) => [
        if (idle != null)
          WarningBlock(tone: Tone.warn, title: texts.ruleIdle, text: idle),
        SunBlock(
          child: AmountField(
            label: texts.ruleAmount,
            controller: _amount,
            currency: currency,
            isLarge: true,
            error: errorOf('amount'),
            textInputAction: TextInputAction.done,
            onChanged: (_) => _handleChange(),
          ),
        ),
        CardGroup(
          children: [
            if (similar != null)
              WarningBlock(
                tone: Tone.info,
                title: texts.ruleSimilar,
                text: texts.ruleSimilarText(
                  ruleRouteText(texts, accounts, similar),
                  targetName(texts, items, similar.target),
                ),
              ),
            AppCard(
              child: CardFields(
                children: [
                  AccountField(
                    label: texts.entryTo,
                    accounts: [
                      for (final account in accounts)
                        if (account.type == AccountType.savings) account,
                    ],
                    value: isToGone
                        ? Account(
                            id: rule.toAccountId,
                            name: accountName(
                              texts,
                              accounts,
                              rule.toAccountId,
                            ),
                            type: AccountType.savings,
                            isPrimary: true,
                            isArchived: true,
                          )
                        : to,
                    error: isToGone
                        ? texts.entryAccountGone
                        : errorOf('toAccountId'),
                    onChanged: (account) => setState(() => _toId = account.id),
                  ),
                  _FromField(
                    accounts: [
                      for (final account in accounts)
                        if (account.id != to.id) account,
                    ],
                    value: _fromId,
                    name: switch (_fromId) {
                      null => texts.ruleAnyAccount,
                      final id => accountName(texts, accounts, id),
                    },
                    hint: _fromId == null && !isToGone
                        ? texts.ruleAnyHint(to.name)
                        : null,
                    error: fromError ?? errorOf('fromAccountId'),
                    onChanged: (id) => setState(() => _fromId = id),
                  ),
                  if (_fromId case final from?
                      when fromError == null && !isToGone)
                    WarningBlock(
                      tone: Tone.warn,
                      title: texts.ruleFromAll(
                        accountName(texts, accounts, from),
                      ),
                      text: texts.ruleFromWhen(
                        accountName(texts, accounts, from),
                        to.name,
                      ),
                    ),
                  if (pots.isEmpty && !isToGone)
                    Text(texts.ruleNoPots)
                  else if (!isToGone)
                    ChipField(
                      label: texts.ruleFor,
                      chips: [
                        for (final pot in pots)
                          Chip(
                            label: targetName(texts, items, pot),
                            isSelected: pot == target,
                            onTap: () => setState(() => _target = pot),
                          ),
                      ],
                    ),
                ],
              ),
            ),
          ],
        ),
        WarningBlock(tone: Tone.info, title: texts.ruleOnlyNew),
      ],
    );
  }
}

/// The account the money leaves, or any.
class _FromField extends StatelessWidget {
  const _FromField({
    required this.accounts,
    required this.value,
    required this.name,
    required this.hint,
    required this.error,
    required this.onChanged,
  });

  final List<Account> accounts;

  /// The id. Null: any account.
  final String? value;
  final String name;
  final String? hint;
  final String? error;
  final ValueChanged<String?> onChanged;

  Future<void> _handleTap(BuildContext context) async {
    const any = '';
    final texts = AppLocalizations.of(context);
    final names = {
      any: texts.ruleAnyAccount,
      for (final account in accounts) account.id: account.name,
    };
    final chosen = await Navigator.of(context).push(
      MaterialPageRoute<String>(
        builder: (_) => ChoiceScreen(
          title: texts.entryFrom,
          values: names.keys.toList(),
          selected: value ?? any,
          labelOf: (id) => names[id]!,
        ),
      ),
    );

    if (chosen != null && context.mounted) {
      onChanged(chosen == any ? null : chosen);
    }
  }

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);

    return LabeledField.choice(
      label: texts.ruleFrom,
      value: name,
      hint: hint,
      error: error,
      onTap: () => _handleTap(context),
    );
  }
}
