import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/pair.dart';
import '../../local/user_data.dart';
import '../app_card.dart';
import '../command_form.dart';
import '../done_message.dart';
import '../feed/feed_notes.dart';
import '../pairs/pair_text.dart';
import '../pairs/pairs_off_block.dart';
import '../screen_layout.dart';
import '../theme.dart';
import '../tone.dart';
import '../warning_block.dart';
import 'break_link_screen.dart';
import 'ledger_builder.dart';
import 'shares_field.dart';

/// The shares that a new expense begins with, and the end of the link (UC-23).
class SharesScreen extends StatefulWidget {
  const SharesScreen({
    required this.data,
    required this.currency,
    required this.timeZone,
    required this.pair,
    super.key,
  });

  final UserData data;

  /// The primary one.
  final Currency currency;

  /// Of the user.
  final String timeZone;

  /// As it was when the screen was opened.
  final Pair pair;

  @override
  State<SharesScreen> createState() => _SharesScreenState();
}

class _SharesScreenState extends State<SharesScreen> {
  late final _draft = SharesDraft(context, widget.pair.defaultShares);

  @override
  void dispose() {
    _draft.dispose();
    super.dispose();
  }

  Future<void> _handleBreak() async {
    final SharesScreen(:data, :currency, :timeZone, :pair) = widget;
    final isBroken = await Navigator.of(context).push(
      MaterialPageRoute<bool>(
        builder: (_) => BreakLinkScreen(
          data: data,
          currency: currency,
          timeZone: timeZone,
          pairId: pair.id,
        ),
      ),
    );

    if (isBroken == true && mounted) {
      closeWith(context, AppLocalizations.of(context).ledgerBroken);
    }
  }

  @override
  Widget build(BuildContext context) => LedgerDataBuilder(
    data: widget.data,
    timeZone: widget.timeZone,
    builder: (context, ledger) {
      final texts = AppLocalizations.of(context);
      if (ledger == null) {
        return ScreenLayout(
          header: BackHeader(title: texts.ledgerSharesAndLink),
          children: [AppCard(child: Text(texts.devicesLoading))],
        );
      }

      final LedgerData(:shown, :isOn) = ledger;
      final SharesScreen(:data, :currency) = widget;
      final pair = ledger.pair(widget.pair.id) ?? widget.pair;
      final name = partnerText(texts, pair);
      final isOffline = shown.offlineSince != null;
      final isActive = pair.status == PairStatus.active;
      final shares = _draft.read(currency);
      final missing = isOffline
          ? texts.connectionNeeded
          : !isActive
          ? texts.ledgerWhomGone
          : shares == null
          ? texts.ledgerPercentMissing
          : jsonEncode(shares.toJson()) ==
                jsonEncode(widget.pair.defaultShares.toJson())
          ? texts.planUnchanged
          : null;
      final colorScheme = Theme.of(context).colorScheme;

      return CommandForm(
        data: data,
        command: missing == null
            ? (id) => SetDefaultShares(id, pairId: pair.id, shares: shares!)
            : null,
        missing: isOn ? missing : texts.moduleOff(texts.sharedExpenses),
        moduleOff: isOn ? null : [PairsOffBlock(data: data)],
        header: (_) => BackHeader(
          title: texts.ledgerSharesAndLink,
          subtitle: isOn ? texts.ledgerWith(name) : null,
        ),
        label: texts.save,
        runningLabel: texts.saving,
        onDone: () => closeWith(context, texts.ledgerUsualSharesSaved),
        secondary: !isOn || !isActive
            ? null
            : ({required mayBeApplied}) => TextButton(
                onPressed: mayBeApplied || isOffline ? null : _handleBreak,
                style: controlStyle(colorScheme, content: colorScheme.error),
                child: Text(texts.ledgerBreak),
              ),
        builder: (_, _) => [
          if (isOffline) OfflineMark(shown: shown),
          if (!isActive)
            Semantics(
              liveRegion: true,
              child: WarningBlock(
                tone: Tone.warn,
                title: texts.ledgerBroken,
                text: texts.ledgerBrokenText,
              ),
            ),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSpace.betweenCards,
              children: [
                SharesField(
                  draft: _draft,
                  name: name,
                  currency: currency,
                  label: texts.ledgerUsualShares,
                  // Amounts are of one expense only.
                  kinds: const [SharesKind.equal, SharesKind.percent],
                  onChanged: () => setState(() {}),
                ),
                Text(
                  texts.ledgerUsualSharesNote,
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(color: colorScheme.onSurfaceVariant),
                ),
              ],
            ),
          ),
        ],
      );
    },
  );
}
