import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/user_data.dart';
import '../accounts/accounts_screen.dart';
import '../day_text.dart';
import '../theme.dart';
import '../tone.dart';
import '../warning_block.dart';
import 'feed_builder.dart';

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
    final since = shown.offlineSince!;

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
            Text(
              texts.feedDataAsOf(
                DateUtils.isSameDay(since, shown.now)
                    ? texts.todayAt(since)
                    : texts.devicesLastSeen(since, since),
              ),
              style: style,
            ),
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
    super.key,
  });

  final bool isUnreadable;
  final UserData data;

  /// The primary one.
  final Currency currency;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);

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
        TextButton(
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => AccountsScreen(data: data, currency: currency),
            ),
          ),
          child: Text(texts.feedOpenAccounts),
        ),
      ],
    );
  }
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
