import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/account.dart';
import '../app_card.dart';
import '../command_form.dart';
import '../entry/entry_builder.dart';
import '../entry/entry_screen.dart';
import '../screen_layout.dart';
import '../theme.dart';
import 'assign_parts.dart';
import 'assign_steps.dart';
import 'assign_subject.dart';

/// Which account the other side of a transfer between own accounts is on. With a
/// savings pot on one of them it goes on to that. Closes with the [Assignment]
/// that is saved (UC-14.3).
class OwnTransferScreen extends StatefulWidget {
  const OwnTransferScreen({required this.subject, super.key});

  /// With at least one account in [AssignSubject.others].
  final AssignSubject subject;

  @override
  State<OwnTransferScreen> createState() => _OwnTransferScreenState();
}

class _OwnTransferScreenState extends State<OwnTransferScreen> {
  late var _other =
      widget.subject.other ??
      firstTo(widget.subject.shown.accounts, widget.subject.account!)!;

  Future<void> _handleStep(
    Future<Assignment?> Function(
      BuildContext context,
      AssignSubject subject,
      Account other,
    )
    open,
  ) async {
    final navigator = Navigator.of(context);
    final saved = await open(context, widget.subject, _other);

    if (mounted && saved != null) navigator.pop(saved);
  }

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final subject = widget.subject;
    final AssignSubject(:isExpense, :purpose, :account) = subject;
    final (from, to) = isExpense ? (account!, _other) : (_other, account!);
    final isSplit = subject.potsOn(to.id).isNotEmpty;
    final isSpend = !isSplit && subject.spendableOn(from.id).isNotEmpty;
    final isUnchanged =
        purpose is OwnTransfer && subject.other?.id == _other.id;

    return CommandForm(
      data: subject.data,
      command: isUnchanged
          ? null
          : (id) => subject.command(
              id,
              const OwnTransfer(),
              otherAccountId: _other.id,
            ),
      missing: isUnchanged ? texts.planUnchanged : null,
      header: (_) =>
          BackHeader(title: texts.assignOwn, subtitle: texts.assignOneSide),
      mainAction: isSplit
          ? (
              label: texts.continueAction,
              onPressed: () => _handleStep(openAloneSplit),
            )
          : isSpend
          ? (
              label: texts.continueAction,
              onPressed: () => _handleStep(openAloneSpend),
            )
          : null,
      label: isSplit
          ? texts.splitPlain
          : isSpend
          ? texts.entryNotFromPot
          : texts.save,
      runningLabel: texts.saving,
      finalRefusal: (error) => assignRefusal(texts, error, subject),
      onDone: () => Navigator.of(context).pop(const OwnTransfer()),
      builder: (_, _) => [
        SubjectBlock(subject: subject),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpace.inline,
            children: [
              AccountField(
                label: isExpense ? texts.assignCameTo : texts.assignLeft,
                accounts: subject.others,
                value: _other,
                onChanged: (account) => setState(() => _other = account),
              ),
              Text(
                texts.assignOtherLater,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
