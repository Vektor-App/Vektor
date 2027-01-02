import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart' hide Chip;
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../amount_field.dart';
import '../chip.dart';
import '../chip_field.dart';
import '../feed/can_spend.dart';
import '../labeled_field.dart';
import '../money_text.dart';
import '../seen_whole.dart';
import '../theme.dart';
import '../tone.dart';
import '../warning_block.dart';

enum SharesKind { equal, percent, amounts }

/// What is typed about the shares. A form keeps it and disposes of it.
class SharesDraft {
  SharesDraft(BuildContext context, ShareSpec shares)
    : kind = switch (shares) {
        EqualShares() => SharesKind.equal,
        PercentShares() => SharesKind.percent,
        AmountShares() => SharesKind.amounts,
      },
      percent = TextEditingController(
        text: shares is PercentShares ? '${shares.own}' : '50',
      ),
      own = TextEditingController(
        text: shares is AmountShares
            ? moneyInputText(context, shares.own)
            : null,
      ),
      partner = TextEditingController(
        text: shares is AmountShares
            ? moneyInputText(context, shares.partner)
            : null,
      );

  SharesKind kind;

  /// Of the user.
  final TextEditingController percent;
  final TextEditingController own;
  final TextEditingController partner;

  /// Null while it is not filled in.
  ShareSpec? read(Currency currency) {
    switch (kind) {
      case SharesKind.equal:
        return const EqualShares();
      case SharesKind.percent:
        final own = int.tryParse(percent.text);

        return own == null || own > 100 ? null : PercentShares(own);
      case SharesKind.amounts:
        final own = AmountField.parse(this.own.text, currency);
        final partner = AmountField.parse(this.partner.text, currency);

        return own == null || partner == null
            ? null
            : AmountShares(own: own, partner: partner);
    }
  }

  /// Amounts begin with what [shares] make of the [amount] of the expense.
  void choose(
    BuildContext context,
    SharesKind next, {
    required ShareSpec? shares,
    required Money? amount,
    required Payer payer,
  }) {
    if (next == SharesKind.amounts &&
        own.text.isEmpty &&
        partner.text.isEmpty &&
        shares != null &&
        amount != null &&
        amount.minor > 0) {
      final parts = partsOf(amount, shares, payer);
      own.text = moneyInputText(context, parts.own);
      partner.text = moneyInputText(context, parts.partner);
    }

    kind = next;
  }

  void dispose() {
    percent.dispose();
    own.dispose();
    partner.dispose();
  }
}

/// Of the user and of the other one. Not for amounts that are not the whole.
({Money own, Money partner}) partsOf(
  Money amount,
  ShareSpec shares,
  Payer payer,
) {
  final (payer: ofPayer, :other) = Shares.split(amount, shares, payer);

  return payer == Payer.me
      ? (own: ofPayer, partner: other)
      : (own: other, partner: ofPayer);
}

/// Whether parts in amounts are the whole [amount]. The others always are.
bool isWhole(Money amount, ShareSpec shares) =>
    shares is! AmountShares || shares.own + shares.partner == amount;

/// How an expense is shared with [name], and what that makes of its [amount].
class SharesField extends StatelessWidget {
  const SharesField({
    required this.draft,
    required this.name,
    required this.currency,
    required this.onChanged,
    this.label,
    this.kinds = SharesKind.values,
    this.amount,
    this.payer = Payer.me,
    this.showsCode = false,
    super.key,
  });

  final SharesDraft draft;
  final String name;
  final Currency currency;

  /// Something in the [draft] is another one now.
  final VoidCallback onChanged;

  /// "Shares" by default.
  final String? label;
  final List<SharesKind> kinds;

  /// Of the expense. Null: there is none, or it is not typed yet.
  final Money? amount;
  final Payer payer;

  /// Of the [currency], see `LedgerData.showsCode`.
  final bool showsCode;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final style = Theme.of(context).textTheme.bodyLarge!;
    final amount = this.amount;
    final shares = draft.read(currency);
    final parts =
        draft.kind == SharesKind.amounts || shares == null || amount == null
        ? null
        : partsOf(amount, shares, payer);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpace.betweenFields,
      children: [
        ChipField(
          label: label ?? texts.ledgerShares,
          chips: [
            for (final kind in kinds)
              Chip(
                label: switch (kind) {
                  SharesKind.equal => texts.ledgerEqual,
                  SharesKind.percent => texts.ledgerPercent,
                  SharesKind.amounts => texts.ledgerAmounts,
                },
                isSelected: kind == draft.kind,
                onTap: () {
                  draft.choose(
                    context,
                    kind,
                    shares: shares,
                    amount: amount,
                    payer: payer,
                  );
                  onChanged();
                },
              ),
          ],
        ),
        if (draft.kind == SharesKind.percent)
          LabeledField(
            label: texts.ledgerPercentOf(texts.ledgerYou),
            controller: draft.percent,
            hint: shares is PercentShares
                ? texts.ledgerPercentText(name, '${100 - shares.own}')
                : null,
            error: shares == null ? texts.ledgerPercentMissing : null,
            keyboardType: TextInputType.number,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(3),
            ],
            textInputAction: TextInputAction.done,
            onChanged: (_) => onChanged(),
          ),
        if (draft.kind == SharesKind.amounts)
          for (final (label, controller) in [
            (texts.ledgerYou, draft.own),
            (name, draft.partner),
          ])
            AmountField(
              label: showsCode ? currencyLabel(label, currency) : label,
              controller: controller,
              currency: currency,
              textInputAction: TextInputAction.next,
              onChanged: (_) => onChanged(),
            ),
        if (parts != null)
          for (final (label, part) in [
            (texts.ledgerYou, parts.own),
            (name, parts.partner),
          ])
            AmountLine(
              label: label,
              amount: part,
              style: style,
              amountStyle: style.copyWith(fontWeight: FontWeight.w700),
            ),
      ],
    );
  }
}

/// The parts in amounts are not the whole [amount], and by how much.
class SharesMismatch extends StatelessWidget {
  const SharesMismatch({required this.shares, required this.amount, super.key});

  final AmountShares shares;
  final Money amount;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final sum = shares.own + shares.partner;
    final rest = amount - sum;

    return SeenWhole(
      child: Semantics(
        liveRegion: true,
        child: WarningBlock(
          tone: Tone.bad,
          title: texts.ledgerMismatch(
            moneyText(context, sum),
            moneyText(context, amount),
          ),
          text: rest.isNegative
              ? texts.ledgerShareOutLess(
                  moneyText(context, Money(rest.minor.abs(), rest.currency)),
                )
              : texts.ledgerShareOutMore(moneyText(context, rest)),
        ),
      ),
    );
  }
}
