import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/time_zone.dart';
import '../../local/user_data.dart';
import '../app_card.dart';
import '../command_form.dart';
import '../done_message.dart';
import '../entry/entry_builder.dart';
import '../feed/feed_builder.dart';
import '../plan/plan_item_name.dart';
import '../plan/plan_note.dart';
import '../screen_layout.dart';
import '../theme.dart';
import '../tone.dart';
import '../warning_block.dart';
import 'savings_text.dart';

/// Takes a goal out of the archive when its account is there too, or is deleted:
/// asks for another one (UC-25).
class RestorePotScreen extends StatefulWidget {
  const RestorePotScreen({
    required this.data,
    required this.timeZone,
    required this.goalId,
    super.key,
  });

  final UserData data;

  /// Of the user.
  final String timeZone;
  final String goalId;

  @override
  State<RestorePotScreen> createState() => _RestorePotScreenState();
}

class _RestorePotScreenState extends State<RestorePotScreen> {
  String? _accountId;

  var _isSending = false;

  @override
  Widget build(BuildContext context) {
    final RestorePotScreen(:data, :timeZone, :goalId) = widget;

    return StreamBuilder(
      stream: data.planItems,
      builder: (_, items) => FeedDataBuilder(
        data: data,
        timeZone: timeZone,
        builder: (context, shown) {
          final texts = AppLocalizations.of(context);
          final all = items.data;

          // The choice of the account would be empty.
          if (shown == null || all == null) {
            return ScreenLayout(
              header: BackHeader(title: texts.potRestoreTitle),
              children: [AppCard(child: Text(texts.devicesLoading))],
            );
          }

          final savings = [
            for (final account in shown.planAccounts)
              if (account.type == AccountType.savings) account,
          ];
          final account = savings
              .where((account) => account.id == _accountId)
              .firstOrNull;

          final item = all.where((item) => item.id == goalId).firstOrNull;
          final goal = item == null || item.isArchived
              ? null
              : item.at(planDay(shown.feed, dayOf(shown.now)));

          // The answer was lost, or another device was first: with another
          // account.
          if (goal case Goal(:final accountId) when !_isSending) {
            return DoneScreen(
              title: texts.potRestoreTitle,
              text: texts.potRestoredOn(
                accountName(texts, shown.accounts, accountId),
              ),
            );
          }

          return CommandForm(
            data: data,
            command: account == null
                ? null
                : (id) => RestoreArchived(
                    id,
                    kind: ArchivedKind.goal,
                    archivedId: goalId,
                    accountId: account.id,
                  ),
            missing: account == null ? texts.sourceAccountMissing : null,
            header: (_) => BackHeader(
              title: texts.potRestoreTitle,
              subtitle: potName(texts, all, goalId),
            ),
            label: texts.archiveRestore,
            runningLabel: texts.saving,
            fieldErrors: {'accountId': texts.entryAccountMissing},
            // The next sync brings the account.
            finalRefusal: (error) => error.code == DomainErrorCode.notFound
                ? Semantics(
                    liveRegion: true,
                    child: WarningBlock(
                      tone: Tone.warn,
                      title: texts.potRestoredElsewhere,
                    ),
                  )
                : null,
            onSubmit: () => setState(() => _isSending = true),
            onFailed: ({required isUnconfirmed}) =>
                setState(() => _isSending = false),
            onDone: () => closeWith(context, texts.potRestored),
            builder: (errorOf, _) => [
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: AppSpace.betweenFields,
                  children: [
                    Text(texts.potRestoreAccount),
                    AccountField(
                      accounts: savings,
                      value: account,
                      error: errorOf('accountId'),
                      onChanged: (account) =>
                          setState(() => _accountId = account.id),
                    ),
                    Text(texts.potBackEmpty),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
