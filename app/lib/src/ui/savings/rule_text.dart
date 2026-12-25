import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/account.dart';
import '../../local/transfer_rule.dart';
import '../feed/feed_builder.dart';
import 'savings_text.dart';

/// `100.00 → Laptop`. The arrow is an icon: the font of the app has none.
class RuleText extends StatelessWidget {
  const RuleText({
    required this.amount,
    required this.name,
    required this.style,
    super.key,
  });

  final String amount;

  /// Of the goal or of the cushion.
  final String name;
  final TextStyle style;

  @override
  Widget build(BuildContext context) => Text.rich(
    TextSpan(
      children: [
        TextSpan(text: '$amount '),
        const WidgetSpan(
          alignment: PlaceholderAlignment.middle,
          child: Icon(Icons.arrow_forward_rounded, size: 16),
        ),
        TextSpan(text: ' $name'),
      ],
    ),
    semanticsLabel: AppLocalizations.of(context).ruleSpoken(amount, name),
    style: style,
  );
}

/// `From Everyday card to Savings account`.
String ruleRouteText(
  AppLocalizations texts,
  List<Account> accounts,
  TransferRule rule,
) {
  final to = accountName(texts, accounts, rule.toAccountId);

  return switch (rule.fromAccountId) {
    null => texts.ruleRouteAny(to),
    final from => texts.ruleRoute(accountName(texts, accounts, from), to),
  };
}

/// Why the [rule] does nothing. Null when it works, and while that is not known.
String? ruleIdleText(
  AppLocalizations texts,
  TransferRule rule,
  FeedData shown,
) {
  final FeedData(:accounts, :feed) = shown;
  bool isActive(String id) => accounts.any((account) => account.id == id);

  if (!isActive(rule.toAccountId) ||
      !isActive(rule.fromAccountId ?? rule.toAccountId)) {
    return texts.ruleIdleAccount;
  }

  if (feed == null ||
      feed.savings.any(
        (view) =>
            view.target == rule.target && view.accountId == rule.toAccountId,
      )) {
    return null;
  }

  return texts.ruleIdleTarget;
}

/// The rule that joins and sets aside a transfer of [minor] between the two
/// accounts.
TransferRule? ruleFor(
  List<TransferRule> rules, {
  required int minor,
  required String fromId,
  required String toId,
}) => rules
    .where(
      (rule) =>
          rule.minor == minor &&
          rule.toAccountId == toId &&
          (rule.fromAccountId ?? fromId) == fromId,
    )
    .firstOrNull;
