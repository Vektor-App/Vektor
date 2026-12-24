import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';
import 'package:vektor_sync/vektor_sync.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/account.dart';
import '../../local/time_zone.dart';
import '../day_text.dart';
import '../money_text.dart';
import '../tone.dart';
import '../warning_block.dart';
import 'discard_record_screen.dart';

/// An entry of this device that the server has refused: why, and what was in it,
/// so it can be entered again (UC-26).
class RefusedRecord extends StatelessWidget {
  const RefusedRecord({
    required this.entry,
    required this.accounts,
    required this.now,
    required this.timeZone,
    required this.onDiscard,
    super.key,
  });

  final OutboxEntry entry;
  final List<Account> accounts;

  /// On the clocks of the user.
  final DateTime now;
  final String timeZone;
  final VoidCallback onDiscard;

  Future<void> _handleDiscard(BuildContext context, String? record) async {
    final isConfirmed = await Navigator.of(context).push(
      MaterialPageRoute<bool>(
        builder: (_) => DiscardRecordScreen(record: record),
      ),
    );

    if (isConfirmed == true) onDiscard();
  }

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final record = switch (entry.command) {
      RecordTransaction(:final accountId, :final amount, :final occurredAt) => (
        accountId: accountId,
        what: moneyText(context, amount),
        at: occurredAt,
      ),
      RecordBalance(:final accountId, :final amount, :final at) => (
        accountId: accountId,
        what: texts.feedRefusedBalance(moneyText(context, amount)),
        at: at,
      ),
      _ => null,
    };
    final account = accounts
        .where((account) => account.id == record?.accountId)
        .firstOrNull;
    final (reason, advice) = switch (entry.failure?.code) {
      DomainErrorCode.notFound => (
        texts.feedRefusedAccount,
        // A balance of another account says nothing about this one.
        entry.command is RecordBalance ? null : texts.feedRefusedAccountText,
      ),
      DomainErrorCode.futureDate => (
        texts.feedRefusedFuture,
        texts.feedRefusedFutureText,
      ),
      DomainErrorCode.alreadyReviewed => (
        texts.feedRefusedReviewed,
        texts.feedRefusedReviewedText,
      ),
      _ => (texts.feedRefusedOther, texts.feedRefusedOtherText),
    };
    final text = record == null
        ? null
        : [
            record.what,
            momentText(context, inTimeZone(record.at, timeZone), now),
            ?account?.name,
          ].join(', ');

    return Semantics(
      liveRegion: true,
      child: WarningBlock(
        tone: Tone.bad,
        title: texts.feedRefused(reason),
        text: [?text, ?advice].join('\n'),
        actions: [
          TextButton(
            onPressed: () => _handleDiscard(context, text),
            child: Text(
              texts.feedDiscard,
              semanticsLabel: record == null
                  ? null
                  : texts.feedDiscardOf(record.what),
            ),
          ),
        ],
      ),
    );
  }
}
