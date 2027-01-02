import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/account.dart';
import '../../local/time_zone.dart';
import '../../local/transfer_rule.dart';
import '../../local/user_data.dart';
import '../app_card.dart';
import '../card_columns.dart';
import '../command_form.dart';
import '../day_text.dart';
import '../done_message.dart';
import '../entry.dart';
import '../feed/can_spend.dart';
import '../feed/feed_builder.dart';
import '../feed/feed_notes.dart';
import '../money_text.dart';
import '../plan/payment_form_screen.dart';
import '../plan/plan_item_name.dart';
import '../plan/plan_note.dart';
import '../plan/schedule_screen.dart';
import '../reserve/reserve_screen.dart';
import '../savings/pot_screen.dart';
import '../savings/rules_screen.dart';
import '../savings/savings_text.dart';
import '../screen_layout.dart';
import '../sun_block.dart';
import '../theme.dart';
import '../tone.dart';
import '../warning_block.dart';
import 'account_form_screen.dart';
import 'archive_text.dart';

/// An item of the plan that is on the account, and the first day with it there.
typedef _Use = ({
  PlanItem item,
  PlanItemData data,
  LocalDate from,

  /// It leaves the account by itself then.
  PlanVersion? leaving,
});

/// Asks before an account is archived. While the plan needs it, shows what to
/// change first instead (UC-25).
class ArchiveAccountScreen extends StatefulWidget {
  const ArchiveAccountScreen({
    required this.data,
    required this.currency,
    required this.timeZone,
    required this.account,
    super.key,
  });

  final UserData data;

  /// The primary one.
  final Currency currency;

  /// Of the user.
  final String timeZone;
  final Account account;

  @override
  State<ArchiveAccountScreen> createState() => _ArchiveAccountScreenState();
}

class _ArchiveAccountScreenState extends State<ArchiveAccountScreen> {
  /// The balance that the server has asked about: the feed with [rev] did not
  /// have it. A newer one does.
  ({Money balance, int? rev})? _asked;

  /// The answer to the last try was lost.
  var _isUnconfirmed = false;

  Future<void> _handleSend(Command command, int? rev) async {
    try {
      await widget.data.submit(command);
    } on DomainError catch (error) {
      if (error.code == DomainErrorCode.balanceNotZero && mounted) {
        setState(
          () => _asked = (
            balance: readMoney(
              error.params['amount'],
              const JsonPlace('amount'),
            ),
            rev: rev,
          ),
        );
      }

      rethrow;
    }
  }

  @override
  Widget build(BuildContext context) {
    final ArchiveAccountScreen(:data, :timeZone, :account) = widget;

    return StreamBuilder(
      stream: data.allAccounts,
      builder: (_, accounts) => StreamBuilder(
        stream: data.planItems,
        builder: (_, planItems) => StreamBuilder(
          stream: data.transferRules,
          builder: (_, rules) => StreamBuilder(
            stream: data.notificationSources,
            builder: (_, sources) => FeedDataBuilder(
              data: data,
              timeZone: timeZone,
              builder: (context, shown) {
                final texts = AppLocalizations.of(context);
                final all = accounts.data;
                final items = planItems.data;
                final saved = rules.data;
                final apps = sources.data;

                if (shown == null ||
                    all == null ||
                    items == null ||
                    saved == null ||
                    apps == null) {
                  return ScreenLayout(
                    header: BackHeader(
                      title: texts.accountArchiveTitle,
                      subtitle: account.name,
                    ),
                    children: [AppCard(child: Text(texts.devicesLoading))],
                  );
                }

                if (_isUnconfirmed &&
                    all.any((one) => one.id == account.id && one.isArchived)) {
                  return DoneScreen(
                    title: texts.accountArchiveTitle,
                    text: texts.accountArchived,
                  );
                }

                final uses = _usesOf(
                  items,
                  planDay(shown.feed, dayOf(shown.now)),
                );
                final ownRules = [
                  for (final rule in saved)
                    if (rule.toAccountId == account.id ||
                        rule.fromAccountId == account.id)
                      rule,
                ];

                return uses.isEmpty && ownRules.isEmpty
                    ? _buildQuestion(context, shown, {
                        for (final app in apps)
                          if (app.accountId == account.id) app.appLabel,
                      })
                    : _buildUses(context, shown, items, uses, ownRules);
              },
            ),
          ),
        ),
      ),
    );
  }

  /// As the server checks it: in force on [day] or planned for later.
  List<_Use> _usesOf(List<PlanItem> items, LocalDate day) {
    bool isHere(PlanItemData? data) => switch (data) {
      IncomeSchedule(:final accountId) ||
      MandatoryPayment(:final accountId) ||
      Goal(:final accountId) ||
      Cushion(:final accountId) ||
      ReserveAccount(:final accountId) => accountId == widget.account.id,
      _ => false,
    };

    /// Of those from [from] on.
    PlanVersion? leaving(PlanItem item, LocalDate from) {
      final later = item.versions.where(
        (version) => version.effectiveFrom.compareTo(from) > 0,
      );

      return later
          .skipWhile((version) => isHere(version.data))
          .where((_) => !isHere(later.last.data))
          .firstOrNull;
    }

    return [
      for (final item in items)
        if (!item.isArchived)
          if (item.at(day) case final data? when isHere(data))
            (item: item, data: data, from: day, leaving: leaving(item, day))
          else if (item.versions
                  .where(
                    (version) =>
                        version.effectiveFrom.compareTo(day) > 0 &&
                        isHere(version.data),
                  )
                  .firstOrNull
              case PlanVersion(:final data?, :final effectiveFrom))
            (
              item: item,
              data: data,
              from: effectiveFrom,
              leaving: leaving(item, effectiveFrom),
            ),
    ];
  }

  Widget _buildUses(
    BuildContext context,
    FeedData shown,
    List<PlanItem> items,
    List<_Use> uses,
    List<TransferRule> rules,
  ) {
    final texts = AppLocalizations.of(context);
    final ArchiveAccountScreen(:data, :currency, :timeZone, :account) = widget;
    final today = dayOf(shown.now);
    void open(Widget screen) =>
        Navigator.of(context)
            .push(MaterialPageRoute<void>(builder: (_) => screen));
    final hasOther = shown.accounts.any(
      (other) =>
          other.id != account.id &&
          other.type == account.type &&
          other.isPrimary == account.isPrimary,
    );

    String? noteOf(String? kind, PlanVersion? leaving) {
      final day = leaving == null
          ? null
          : dayText(context, leaving.effectiveFrom, today: today);
      final lines = [
        ?kind,
        if (day != null)
          leaving!.data == null
              ? texts.planDeletedLater(day)
              : texts.accountUseMoves(day),
      ];

      return lines.isEmpty ? null : lines.join('\n');
    }

    return ScreenLayout(
      header: BackHeader(
        title: texts.accountArchiveTitle,
        subtitle: account.name,
      ),
      actions: [
        MainButton(
          label: texts.accountArchiveBack,
          onPressed: () => Navigator.of(context).pop(),
        ),
      ],
      children: [
        if (shown.offlineSince != null) OfflineMark(shown: shown),
        WarningBlock(
          tone: Tone.bad,
          title: texts.accountArchiveNotYet,
          text: hasOther || uses.isEmpty
              ? texts.accountArchiveFirst
              : texts.accountArchiveNoOther,
          actions: [
            if (!hasOther && uses.isNotEmpty)
              TextButton(
                onPressed: () => open(
                  AccountFormScreen(
                    data: data,
                    currency: currency,
                    type: account.type,
                  ),
                ),
                child: Text(texts.addAccount),
              ),
          ],
        ),
        AppCard(
          hasRows: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpace.inline,
            children: [
              for (final (:item, data: content, :from, :leaving) in uses)
                switch (content) {
                  IncomeSchedule() => Entry(
                    title: texts.payoutDay,
                    text: noteOf(texts.payoutDayOf('${content.day}'), leaving),
                    onTap: () => open(
                      ScheduleScreen(
                        data: data,
                        itemId: item.id,
                        schedule: content,
                        accounts: shown.planAccounts,
                        today: today,
                        nextPayout: shown.feed?.canSpend.nextExpectedPayout,
                      ),
                    ),
                  ),
                  MandatoryPayment(:final name, :final amount) => Entry(
                    title: name,
                    value: moneyText(context, amount),
                    text: noteOf(texts.accountUsePayment, leaving),
                    onTap: () => open(
                      PaymentFormScreen(
                        data: data,
                        currency: currency,
                        accounts: shown.planAccounts,
                        today: today,
                        feed: shown.feed,
                        from: from,
                        item: item,
                      ),
                    ),
                  ),
                  ReserveAccount() => Entry(
                    title: texts.breakdownReserve,
                    text: noteOf(null, leaving),
                    onTap: () => open(
                      ReserveScreen(
                        data: data,
                        currency: currency,
                        timeZone: timeZone,
                      ),
                    ),
                  ),
                  _ => Entry(
                    title: potName(texts, items, item.id),
                    text: noteOf(
                      content is Goal ? texts.savingsUnnamed : null,
                      leaving,
                    ),
                    onTap: () => open(
                      PotScreen(
                        data: data,
                        currency: currency,
                        timeZone: timeZone,
                        itemId: item.id,
                        from: from,
                      ),
                    ),
                  ),
                },
              if (rules.isNotEmpty)
                Entry(
                  title: texts.rules,
                  text: [
                    for (final TransferRule(:minor, :target) in rules)
                      texts.accountInUseRule(
                        moneyText(context, Money(minor, currency)),
                        targetName(texts, items, target),
                      ),
                  ].join(', '),
                  onTap: () => open(
                    RulesScreen(
                      data: data,
                      currency: currency,
                      timeZone: timeZone,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  /// [apps]: those whose notifications are recorded on the account.
  Widget _buildQuestion(
    BuildContext context,
    FeedData shown,
    Set<String> apps,
  ) {
    final texts = AppLocalizations.of(context);
    final ArchiveAccountScreen(:data, :account) = widget;
    final feed = shown.feed;
    final view = feed?.current.balances
        .where((balance) => balance.accountId == account.id)
        .firstOrNull;
    final balance = switch (_asked) {
      (:final balance, :final rev) when rev == feed?.rev => balance,
      _ => view?.available,
    };
    final isNotZero = balance != null && balance.minor != 0;
    final effect = balance == null
        ? null
        : canSpendEffect(
            context,
            account,
            Money(-balance.minor, balance.currency),
            view?.besides,
          );
    final isLast =
        account.isPrimary &&
        account.type == AccountType.everyday &&
        shown.accounts.every(
          (other) =>
              other.id == account.id ||
              !other.isPrimary ||
              other.type != AccountType.everyday,
        );

    return CommandForm(
      data: data,
      command: (id) => ArchiveAccount(
        id,
        accountId: account.id,
        balanceConfirmed: isNotZero,
      ),
      send: (command) => _handleSend(command, feed?.rev),
      header: (_) =>
          BackHeader(title: texts.accountArchiveTitle, subtitle: account.name),
      label: texts.archiveAction,
      runningLabel: texts.saving,
      finalRefusal: (error) => switch (error.code) {
        // The next sync brings what it is used for.
        DomainErrorCode.accountInUse ||
        DomainErrorCode.accountHasSavings => Semantics(
          liveRegion: true,
          child: WarningBlock(
            tone: Tone.bad,
            title: texts.accountArchiveNotYet,
            text: texts.accountInUse,
          ),
        ),
        // It is asked below, and the button is that of the answer.
        DomainErrorCode.balanceNotZero => const SizedBox.shrink(),
        _ => null,
      },
      onSubmit: () => setState(() => _isUnconfirmed = false),
      onFailed: ({required isUnconfirmed}) =>
          setState(() => _isUnconfirmed = isUnconfirmed),
      onDone: () => closeWith(context, texts.accountArchived, true),
      secondary: ({required mayBeApplied}) => TextButton(
        onPressed: mayBeApplied ? null : () => Navigator.of(context).pop(),
        child: Text(texts.endDeviceKeep),
      ),
      builder: (_, _) => [
        CardGroup(
          children: [
            if (balance != null) _Balance(balance: balance),
            if (isNotZero || effect != null)
              Semantics(
                liveRegion: true,
                child: WarningBlock(
                  tone: Tone.warn,
                  title: isNotZero
                      ? texts.accountArchiveBalance(moneyText(context, balance))
                      : texts.accountArchiveHolds,
                  text: isNotZero && view?.besides != null
                      ? texts.accountArchiveWithHolds(
                          effect ?? texts.canSpendSame,
                        )
                      : effect ?? texts.canSpendSame,
                ),
              ),
          ],
        ),
        if (isLast)
          WarningBlock(tone: Tone.warn, title: texts.accountArchiveLast),
        AppCard(
          child: CardGroup(
            children: [
              Text(texts.accountArchiveHistory),
              if (apps.isNotEmpty)
                Text(texts.accountArchiveApps(apps.join(', '))),
            ],
          ),
        ),
      ],
    );
  }
}

class _Balance extends StatelessWidget {
  const _Balance({required this.balance});

  final Money balance;

  @override
  Widget build(BuildContext context) => SunBlock(
    isNegative: balance.isNegative,
    child: Builder(
      builder: (context) {
        final textTheme = Theme.of(context).textTheme;

        return MergeSemantics(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                AppLocalizations.of(context).balanceNow,
                style: textTheme.bodyLarge,
              ),
              MainNumber(amount: balance, style: textTheme.displayMedium),
            ],
          ),
        );
      },
    ),
  );
}
