import 'package:material_ui/material_ui.dart' hide Split;
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/account.dart';
import '../../local/account_transaction.dart';
import '../../local/transfer.dart';
import '../../local/user_data.dart';
import '../history/transaction_text.dart';
import '../money_text.dart';
import '../refusal_block.dart';
import '../screen_layout.dart';
import '../seen_whole.dart';
import '../single_action.dart';
import '../theme.dart';
import '../tone.dart';
import '../warning_block.dart';
import 'savings_text.dart';
import 'savings_used.dart';

/// What a transfer rule has set aside, with a way to take it back (UC-6.5).
class SetAsideByRuleBlock extends StatefulWidget {
  const SetAsideByRuleBlock({
    required this.data,
    required this.byRule,
    required this.origin,
    required this.savings,
    required this.isOffline,
    this.onOpen,
    super.key,
  });

  final UserData data;
  final SetAsideByRule byRule;

  /// Which transaction it is, see [byRuleOrigin].
  final String origin;

  /// The goals and the cushion of the plan. Null when there is no feed.
  final List<SavingsView>? savings;
  final bool isOffline;

  /// Opens the transaction. Null when it is open.
  final VoidCallback? onOpen;

  @override
  State<SetAsideByRuleBlock> createState() => _SetAsideByRuleBlockState();
}

class _SetAsideByRuleBlockState extends State<SetAsideByRuleBlock>
    with SingleAction {
  /// The same one after a lost answer.
  late final _id = widget.data.newCommandId();

  void _handleUndo() => start(() => widget.data.takeBack(_id, widget.byRule));

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final SetAsideByRuleBlock(
      :data,
      :byRule,
      :origin,
      :savings,
      :isOffline,
      :onOpen,
    ) = widget;

    return StreamBuilder(
      stream: data.planItems,
      builder: (context, items) {
        final rule = texts.ruleSpoken(
          moneyText(context, byRule.amount),
          targetName(texts, items.data ?? const [], byRule.target),
        );

        return buildAction(({
          required isRunning,
          required isEdited,
          required error,
        }) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpace.inline,
            children: [
              if (error != null)
                SeenWhole(
                  child: error.code == DomainErrorCode.savingsUsed
                      ? SavingsUsedBlock(
                          data: data,
                          ids: error.params['list'],
                          savings: savings,
                        )
                      : RefusalBlock(code: error.code),
                ),
              WarningBlock(
                tone: Tone.info,
                title: texts.byRule,
                text: onOpen == null ? rule : '$rule\n$origin',
                actions: [
                  if (onOpen != null)
                    TextButton(
                      onPressed: onOpen,
                      child: Text(
                        texts.transferOpen,
                        semanticsLabel: '${texts.transferOpen}: $rule, $origin',
                      ),
                    ),
                  TextButton(
                    onPressed: isRunning || isOffline ? null : _handleUndo,
                    child: Text(
                      isRunning ? texts.saving : texts.byRuleUndo,
                      semanticsLabel: isRunning
                          ? null
                          : texts.byRuleUndoOf('$rule, $origin'),
                    ),
                  ),
                ],
              ),
              if (isOffline) ButtonNote(texts.savingsOffline),
            ],
          );
        });
      },
    );
  }
}

/// Where the money is after [SetAsideByRuleBlock]. Nothing when it was set aside
/// again.
class TakenBackBlock extends StatelessWidget {
  const TakenBackBlock({
    required this.data,
    required this.byRule,
    required this.transaction,
    this.onOpen,
    super.key,
  });

  final UserData data;
  final SetAsideByRule byRule;
  final AccountTransaction transaction;

  /// Opens the [transaction]. Null when it is open.
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) => StreamBuilder(
    stream: data.transfers,
    builder: (context, transfers) {
      final texts = AppLocalizations.of(context);
      final transfer = transferOf(transfers.data ?? const [], transaction);
      if (!transfers.hasData || transfer?.assignment is ToSavings) {
        return const SizedBox.shrink();
      }

      return SeenWhole(
        child: Semantics(
          liveRegion: true,
          child: WarningBlock(
            tone: Tone.ok,
            title: texts.byRuleUndone(moneyText(context, byRule.amount)),
            text: transaction.isWaiting
                ? texts.byRuleNowReview
                : transaction.isTransfer
                ? texts.byRuleNowTransfer
                : transaction.minor < 0
                ? texts.byRuleNowSpent
                : texts.byRuleNowCame,
            actions: [
              if (onOpen != null)
                TextButton(onPressed: onOpen, child: Text(texts.transferOpen)),
              TextButton(
                onPressed: data.hideTakenBack,
                child: Text(texts.transferHide),
              ),
            ],
          ),
        ),
      );
    },
  );
}

/// `Dec 24, 14:20, from Card · Bank`: when the [transaction] was, on which
/// account and what it is called. [now] is on the clocks of [timeZone].
String byRuleOrigin(
  BuildContext context,
  AccountTransaction transaction,
  List<Account> accounts,
  DateTime now,
  String timeZone,
) {
  final texts = AppLocalizations.of(context);
  final moment = transactionMomentText(context, transaction, now, timeZone);
  final account = accountName(texts, accounts, transaction.accountId);

  return [
    transaction.minor < 0
        ? texts.byRuleFrom(moment, account)
        : texts.byRuleTo(moment, account),
    ?transaction.merchant,
  ].join(' · ');
}
