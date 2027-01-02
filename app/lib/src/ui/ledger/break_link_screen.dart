import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/user_data.dart';
import '../app_card.dart';
import '../card_columns.dart';
import '../command_form.dart';
import '../feed/feed_notes.dart';
import '../pairs/pair_text.dart';
import '../pairs/pairs_off_block.dart';
import '../screen_layout.dart';
import 'ledger_builder.dart';
import 'ledger_text.dart';

/// Asks before the link with a joint payer is broken. Closes with true.
class BreakLinkScreen extends StatelessWidget {
  const BreakLinkScreen({
    required this.data,
    required this.timeZone,
    required this.pairId,
    super.key,
  });

  final UserData data;

  /// Of the user.
  final String timeZone;
  final String pairId;

  @override
  Widget build(BuildContext context) => LedgerDataBuilder(
    data: data,
    timeZone: timeZone,
    builder: (context, ledger) {
      final texts = AppLocalizations.of(context);
      final pair = ledger?.pair(pairId);

      if (ledger == null || pair == null) {
        return ScreenLayout(
          header: BackHeader(title: texts.ledgerBreak),
          children: [
            AppCard(
              child: Text(
                ledger == null ? texts.devicesLoading : texts.ledgerGone,
              ),
            ),
          ],
        );
      }

      final LedgerData(:shown, :isOn) = ledger;
      // A ledger that is only hidden can be ended too.
      final isHidden = ledger.offFor(pair.currency) != null;
      final name = partnerText(texts, pair);
      final isOffline = shown.offlineSince != null;
      final missing = isOffline ? texts.connectionNeeded : null;

      return CommandForm(
        data: data,
        // Also when it is broken by now: then nothing changes.
        command: missing == null ? (id) => BreakPair(id, pairId: pairId) : null,
        missing: isOn ? missing : texts.moduleOff(texts.sharedExpenses),
        moduleOff: isOn ? null : [PairsOffBlock(data: data)],
        header: (_) => BackHeader(
          title: isOn ? texts.ledgerBreakTitle(name) : texts.ledgerBreak,
        ),
        label: texts.ledgerBreak,
        runningLabel: texts.saving,
        isDestructive: true,
        onDone: () => Navigator.of(context).pop(true),
        secondary: ({required mayBeApplied}) => TextButton(
          onPressed: mayBeApplied ? null : () => Navigator.of(context).pop(),
          child: Text(texts.endDeviceKeep),
        ),
        builder: (_, _) => [
          if (isOffline) OfflineMark(shown: shown),
          AppCard(
            child: CardGroup(
              children: [
                Text(texts.ledgerBreakText),
                Text(texts.ledgerBreakFinal),
                if (shown.feed != null && !isHidden)
                  Text(
                    ledgerBalanceText(
                      context,
                      name,
                      ledger.balanceOf(pair),
                      showsCode: ledger.showsCode(pair.currency),
                    ),
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
              ],
            ),
          ),
        ],
      );
    },
  );
}
