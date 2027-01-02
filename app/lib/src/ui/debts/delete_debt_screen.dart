import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/account_transaction.dart';
import '../../local/debt.dart';
import '../../local/user_data.dart';
import '../accounts/restore_button.dart';
import '../app_card.dart';
import '../card_columns.dart';
import '../command_form.dart';
import '../feed/feed_notes.dart';
import '../screen_layout.dart';
import '../theme.dart';
import '../tone.dart';
import '../warning_block.dart';
import 'debt_text.dart';
import 'debts_builder.dart';
import 'debts_off_block.dart';

/// Asks before a [record] of a debt is deleted, with what becomes of the debt
/// and of its transaction. Closes with true.
class DeleteDebtScreen extends StatefulWidget {
  const DeleteDebtScreen({
    required this.data,
    required this.currency,
    required this.timeZone,
    required this.record,
    super.key,
  });

  final UserData data;

  /// The primary one.
  final Currency currency;

  /// Of the user.
  final String timeZone;
  final DebtRecord record;

  @override
  State<DeleteDebtScreen> createState() => _DeleteDebtScreenState();
}

class _DeleteDebtScreenState extends State<DeleteDebtScreen> {
  /// The balance when the command was sent: the new one can come before the
  /// answer.
  Money? _sentBalance;

  @override
  Widget build(BuildContext context) => StreamBuilder(
    stream: widget.data.settings,
    builder: (_, settings) => StreamBuilder(
      stream: widget.data.reviewItems,
      builder: (_, items) => StreamBuilder(
        stream: widget.data.transactions,
        builder: (_, transactions) => StreamBuilder(
          stream: widget.data.duplicates,
          builder: (_, duplicates) => DebtsDataBuilder(
            data: widget.data,
            timeZone: widget.timeZone,
            builder: (context, debts) => switch ((
              settings.data,
              items.data,
              transactions.data,
              duplicates.data,
              debts,
            )) {
              (
                final settings?,
                final items?,
                final transactions?,
                final duplicates?,
                final debts?,
              ) =>
                _build(
                  context,
                  debts,
                  settings.threshold,
                  transactions,
                  asked: {
                    for (final item in items) item.transactionId,
                    for (final item in duplicates)
                      if (item.isWaiting) item.laterId,
                  },
                ),
              _ => ScreenLayout(
                header: BackHeader(
                  title: AppLocalizations.of(context).debtDeleteTitle,
                ),
                children: [
                  AppCard(
                    child: Text(AppLocalizations.of(context).devicesLoading),
                  ),
                ],
              ),
            },
          ),
        ),
      ),
    ),
  );

  Widget _build(
    BuildContext context,
    DebtsData debts,
    Money? threshold,
    List<AccountTransaction> transactions, {
    // The transactions that are or were in the review.
    required Set<String> asked,
  }) {
    final texts = AppLocalizations.of(context);
    final DeleteDebtScreen(:data, :currency, :record) = widget;
    final DebtRecord(:kind, :minor, :counterpartyId) = record;
    final person = debts.person(counterpartyId);
    final balance = _sentBalance ?? debts.balanceOf(counterpartyId, currency);
    final transaction = transactions
        .where((one) => one.id == record.transactionId)
        .firstOrNull;
    final isInArchive =
        transaction != null &&
        debts.shown.accounts.every((one) => one.id != transaction.accountId);
    final archivedPerson = person != null && person.isArchived ? person : null;
    final isOffline = debts.shown.offlineSince != null;
    final isOff = !debts.isOn;
    final missing = isOffline
        ? texts.connectionNeeded
        : isInArchive
        ? texts.accountRestoreFirst
        : archivedPerson != null
        ? texts.personRestoreFirst
        : null;
    // It waits again when it is large or was decided there, whatever its amount.
    final waits =
        threshold != null && minor >= threshold.minor ||
        asked.contains(record.transactionId);

    return CommandForm(
      // It was refused only until the account and the person were back.
      key: ValueKey((isInArchive, archivedPerson == null)),
      data: data,
      command: missing != null
          ? null
          : (id) => DeleteDebtRecord(id, recordId: record.id),
      missing: isOff ? texts.moduleOff(texts.debts) : missing,
      moduleOff: isOff ? [DebtsOffBlock(data: data)] : null,
      header: (_) => BackHeader(
        title: texts.debtDeleteTitle,
        subtitle: isOff ? null : person?.name,
      ),
      label: texts.deleteAction,
      runningLabel: texts.deleteRunning,
      isDestructive: true,
      finalRefusal: (error) => error.code != DomainErrorCode.invalidPayload
          ? null
          : Semantics(
              liveRegion: true,
              // This device is told in a moment which of the two it is.
              child: WarningBlock(
                tone: Tone.bad,
                title: person == null
                    ? texts.debtInArchive
                    : transaction == null
                    ? texts.debtPersonInArchive(person.name)
                    : texts.debtEitherInArchive(person.name),
              ),
            ),
      onSubmit: () => setState(() => _sentBalance = balance),
      onFailed: ({required isUnconfirmed}) {
        if (!isUnconfirmed) setState(() => _sentBalance = null);
      },
      onDone: () => Navigator.of(context).pop(true),
      secondary: ({required mayBeApplied}) => TextButton(
        onPressed: mayBeApplied ? null : () => Navigator.of(context).pop(),
        child: Text(texts.endDeviceKeep),
      ),
      builder: (_, _) => [
        if (isOffline) OfflineMark(shown: debts.shown),
        if (isInArchive)
          WarningBlock(tone: Tone.info, title: texts.debtInArchive),
        if (archivedPerson case Counterparty(:final id, :final name))
          CardGroup(
            children: [
              WarningBlock(
                tone: Tone.info,
                title: texts.debtPersonInArchive(name),
              ),
              RestoreButton(
                data: data,
                kind: ArchivedKind.counterparty,
                id: id,
                name: name,
                label: texts.archiveRestore,
                done: texts.personRestored,
                isOffline: isOffline,
              ),
            ],
          ),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpace.betweenCards,
            children: [
              Text(
                texts.debtOwesAmount(
                  debtKindText(texts, kind),
                  debtMoneyText(context, Money(minor, currency)),
                ),
                style: Theme.of(context).textTheme.titleMedium,
              ),
              if (person != null && debts.shown.feed != null)
                DebtChange(
                  name: person.name,
                  was: balance,
                  becomes: Money(
                    balance.minor - (kind.isGiven ? minor : -minor),
                    currency,
                  ),
                ),
              Text(
                record.transactionId == null
                    ? texts.debtDeleteCash
                    : waits
                    ? texts.debtDeleteReview
                    : kind.isGiven
                    ? texts.debtDeleteEveryday
                    : texts.debtDeleteIncome,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
