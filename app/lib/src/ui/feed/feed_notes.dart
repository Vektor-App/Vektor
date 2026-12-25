import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/user_data.dart';
import '../accounts/accounts_screen.dart';
import '../day_text.dart';
import '../entry/balance_screen.dart';
import '../theme.dart';
import '../tone.dart';
import '../warning_block.dart';
import 'feed_builder.dart';

/// How old the data is. Only while there is no connection.
String dataAsOfText(AppLocalizations texts, FeedData shown) {
  final since = shown.offlineSince!;

  return texts.feedDataAsOf(
    DateUtils.isSameDay(since, shown.now)
        ? texts.todayAt(since)
        : texts.devicesLastSeen(since, since),
  );
}

/// There is no connection: how old the numbers are.
class OfflineMark extends StatelessWidget {
  const OfflineMark({required this.shown, super.key});

  final FeedData shown;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final (:background, :foreground) = Tone.info.colors(context);
    final style = Theme.of(context).textTheme.bodyMedium
        ?.copyWith(color: foreground, fontWeight: FontWeight.w700);

    return MergeSemantics(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        decoration: BoxDecoration(
          color: background,
          borderRadius: const BorderRadius.all(AppRadius.inner),
        ),
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          spacing: AppSpace.inline,
          children: [
            Text(dataAsOfText(texts, shown), style: style),
            Text(texts.feedOffline, style: style),
          ],
        ),
      ),
    );
  }
}

/// Instead of every number when there is no feed: why, and what to do.
class NoFeedBlock extends StatelessWidget {
  const NoFeedBlock({
    required this.isUnreadable,
    required this.data,
    required this.currency,
    required this.timeZone,
    super.key,
  });

  final bool isUnreadable;
  final UserData data;

  /// The primary one.
  final Currency currency;

  /// Of the user.
  final String timeZone;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    void open(Widget screen) =>
        Navigator.of(context)
            .push(MaterialPageRoute<void>(builder: (_) => screen));
    Future<void> handleBalance() async {
      final account = await data.entryAccount();
      if (account == null || !context.mounted) return;
      // A second quick tap: the screen is open already.
      if (ModalRoute.isCurrentOf(context) == false) return;

      open(
        BalanceScreen(
          data: data,
          currency: currency,
          timeZone: timeZone,
          account: account,
        ),
      );
    }

    if (isUnreadable) {
      return WarningBlock(
        tone: Tone.warn,
        title: texts.feedUnreadable,
        text: texts.feedUnreadableText,
      );
    }

    return WarningBlock(
      tone: Tone.bad,
      title: texts.feedNotCounted,
      text: texts.feedNotCountedText,
      actions: [
        TextButton(onPressed: handleBalance, child: Text(texts.balanceTitle)),
        TextButton(
          onPressed: () => open(
            AccountsScreen(data: data, currency: currency, timeZone: timeZone),
          ),
          child: Text(texts.feedOpenAccounts),
        ),
      ],
    );
  }
}

/// Some transactions wait for the user to say if they are repeats.
class DuplicatesNote extends StatelessWidget {
  const DuplicatesNote({required this.count, required this.onOpen, super.key});

  final int count;

  /// Opens the "review" queue.
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);

    return WarningBlock(
      tone: Tone.warn,
      title: texts.duplicatesWaiting(count),
      text: texts.duplicatesWaitingText,
      actions: [
        TextButton(onPressed: onOpen, child: Text(texts.duplicatesOpen)),
      ],
    );
  }
}

/// Some records are only on this device.
class ProvisionalMark extends StatelessWidget {
  const ProvisionalMark({super.key});

  @override
  Widget build(BuildContext context) => Text(
    AppLocalizations.of(context).feedProvisional,
    style: Theme.of(context).textTheme.bodySmall
        ?.copyWith(fontWeight: FontWeight.w700),
  );
}

/// "Can spend" is counted from a balance that is older than 3 days.
class OldBalanceMark extends StatelessWidget {
  const OldBalanceMark({required this.asOf, required this.today, super.key});

  /// On the clocks of the user.
  final LocalDate asOf;
  final LocalDate today;

  @override
  Widget build(BuildContext context) => Text(
    AppLocalizations.of(context)
        .feedBalanceAsOf(dayText(context, asOf, today: today)),
    style: Theme.of(context).textTheme.bodySmall
        ?.copyWith(fontWeight: FontWeight.w700),
  );
}
