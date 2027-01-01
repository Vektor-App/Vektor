import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/pair.dart';
import '../../local/time_zone.dart';
import '../../local/user_data.dart';
import '../app_card.dart';
import '../card_columns.dart';
import '../day_text.dart';
import '../debts/debt_text.dart';
import '../empty_state.dart';
import '../entry.dart';
import '../feed/feed_builder.dart';
import '../feed/feed_notes.dart';
import '../ledger/ledger_screen.dart';
import '../pill.dart';
import '../refusal_block.dart';
import '../screen_layout.dart';
import '../seen_whole.dart';
import '../single_action.dart';
import '../theme.dart';
import '../tone.dart';
import '../warning_block.dart';
import '../whole_words.dart';
import 'invite_screen.dart';
import 'pair_text.dart';
import 'pairs_off_block.dart';

/// The other users with whom shared expenses are kept, and the invitations
/// (UC-22).
class PairsScreen extends StatefulWidget {
  const PairsScreen({
    required this.data,
    required this.currency,
    required this.timeZone,
    super.key,
  });

  final UserData data;

  /// The primary one.
  final Currency currency;

  /// Of the user.
  final String timeZone;

  @override
  State<PairsScreen> createState() => _PairsScreenState();
}

class _PairsScreenState extends State<PairsScreen> with SingleAction {
  /// What the last tap was for, as it was then.
  Pair? _tapped;

  void _handleInvite() => Navigator.of(context).push(
    MaterialPageRoute<void>(builder: (_) => InviteScreen(data: widget.data)),
  );

  void _handleLedger(Pair pair) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => LedgerScreen(
        data: widget.data,
        currency: widget.currency,
        timeZone: widget.timeZone,
        pairId: pair.id,
      ),
    ),
  );

  void _handleAnswer(Pair pair, {required bool accept}) {
    final texts = AppLocalizations.of(context);

    _send(
      pair,
      (id) => AnswerInvitation(id, pairId: pair.id, accept: accept),
      accept
          ? texts.pairsAccepted(partnerText(texts, pair))
          : texts.pairsDeclined,
    );
  }

  void _handleAgain(Pair pair) => _send(
    pair,
    (id) => InvitePartner(id, login: pair.partner!),
    AppLocalizations.of(context).pairsInviteSent,
  );

  /// After a lost answer another tap changes nothing twice: the pair is in that
  /// state already.
  void _send(Pair pair, Command Function(CommandId id) command, String done) {
    final UserData(:submit, :newCommandId) = widget.data;
    final answered = AppLocalizations.of(context).pairsAnswered;

    _tapped = pair;
    start(() async {
      final result = await submit(command(newCommandId()));

      if (mounted) {
        ScaffoldMessenger.of(context)
          ..removeCurrentSnackBar()
          ..showSnackBar(
            SnackBar(content: Text(result == null ? answered : done)),
          );
      }
    });
  }

  @override
  Widget build(BuildContext context) => StreamBuilder(
    stream: widget.data.settings,
    builder: (_, settings) => StreamBuilder(
      stream: widget.data.pairs,
      builder: (_, pairs) => FeedDataBuilder(
        data: widget.data,
        timeZone: widget.timeZone,
        builder: (context, shown) => settings.data?.hasSharedExpenses == false
            ? ScreenLayout(
                header: BackHeader(
                  title: AppLocalizations.of(context).sharedExpenses,
                ),
                children: [PairsOffBlock(data: widget.data)],
              )
            : _build(context, pairs.data, shown),
      ),
    ),
  );

  Widget _build(BuildContext context, List<Pair>? pairs, FeedData? shown) {
    final texts = AppLocalizations.of(context);
    final header = BackHeader(
      title: texts.sharedExpenses,
      subtitle: texts.pairsText,
    );

    if (pairs == null || shown == null) {
      return ScreenLayout(
        header: header,
        children: [AppCard(child: Text(texts.devicesLoading))],
      );
    }

    final isOffline = shown.offlineSince != null;
    final received = pairs.where((pair) => pair.isReceived);
    final linked = pairs.where((pair) => pair.isLinked);
    final sent = pairs.where((pair) => pair.isSent);
    final isEmpty = received.isEmpty && linked.isEmpty && sent.isEmpty;
    final onInvite = isOffline ? null : _handleInvite;

    return buildAction(({
      required isRunning,
      required isEdited,
      required error,
    }) {
      final canTap = !isOffline && !isRunning;
      final tapped = error == null ? null : _tapped;
      final refusal = tapped == null
          ? null
          : _Refusal(error: error!, pair: tapped);

      // Not when the data shows that the tap has done its work, or that another
      // device did.
      Widget? refusalOf(Pair pair) =>
          pair.id == tapped?.id && pair.status == tapped?.status
          ? refusal
          : null;

      return ScreenLayout(
        header: header,
        actions: [
          // The answer is what matters then.
          if (received.isNotEmpty)
            SecondaryButton(label: texts.pairsInvite, onPressed: onInvite)
          else if (!isEmpty)
            MainButton(label: texts.pairsInvite, onPressed: onInvite),
          if (isOffline) ButtonNote(texts.connectionNeeded),
        ],
        children: [
          if (isOffline) OfflineMark(shown: shown),
          if (refusal != null && pairs.every((pair) => pair.id != tapped?.id))
            refusal,
          for (final pair in received)
            _ReceivedCard(
              login: partnerText(texts, pair),
              refusal: refusalOf(pair),
              onAnswer: canTap
                  ? (accept) => _handleAnswer(pair, accept: accept)
                  : null,
            ),
          if (isEmpty)
            EmptyState(
              title: texts.pairsEmpty,
              text: texts.pairsEmptyText,
              action: (label: texts.pairsInvite, onPressed: onInvite),
            ),
          if (linked.isNotEmpty)
            AppCard(
              hasRows: true,
              child: Column(
                spacing: AppSpace.inline,
                children: [
                  for (final pair in linked)
                    _LinkedEntry(
                      pair: pair,
                      balance: shown.feed?.shared
                          .where((view) => view.pairId == pair.id)
                          .firstOrNull
                          ?.balance,
                      onTap: () => _handleLedger(pair),
                    ),
                ],
              ),
            ),
          for (final pair in sent)
            _SentCard(
              pair: pair,
              sentOn: dayText(
                context,
                dayOf(inTimeZone(pair.invitedAt, widget.timeZone)),
                today: dayOf(shown.now),
              ),
              refusal: refusalOf(pair),
              onAgain: canTap ? () => _handleAgain(pair) : null,
            ),
        ],
      );
    });
  }
}

/// Opens the ledger with a joint payer.
class _LinkedEntry extends StatelessWidget {
  const _LinkedEntry({
    required this.pair,
    required this.balance,
    required this.onTap,
  });

  final Pair pair;

  /// Null: nothing was recorded yet, or there are no numbers.
  final Money? balance;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final balance = this.balance;
    final isBroken = pair.status == PairStatus.broken;

    return Entry(
      title: partnerText(texts, pair),
      text: [
        if (balance != null)
          balance.minor == 0
              ? texts.ledgerSettled
              : balance.isNegative
              ? texts.ledgerYouOwe
              : texts.ledgerOwesYou
        else if (!isBroken)
          texts.pairsActive,
        if (isBroken) texts.pairsBroken,
      ].join(', '),
      value: balance == null ? null : debtMoneyText(context, balance),
      onTap: onTap,
    );
  }
}

/// Why nothing came of the tap on the [pair].
class _Refusal extends StatelessWidget {
  const _Refusal({required this.error, required this.pair});

  final DomainError error;
  final Pair pair;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final title = pairRefusalText(
      texts,
      error,
      partnerText(texts, pair),
      isInList: true,
    );
    if (title == null) {
      return RefusalBlock(code: error.code, params: error.params);
    }

    return SeenWhole(
      child: Semantics(
        liveRegion: true,
        child: WarningBlock(
          tone: Tone.bad,
          title: title,
          text: pair.isReceived ? texts.pairsOtherCurrencyText : null,
        ),
      ),
    );
  }
}

/// An invitation that waits for the answer of this user.
class _ReceivedCard extends StatelessWidget {
  const _ReceivedCard({
    required this.login,
    required this.refusal,
    required this.onAnswer,
  });

  final String login;

  /// Of the last answer.
  final Widget? refusal;

  /// Null: disabled.
  final ValueChanged<bool>? onAnswer;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final ThemeData(:colorScheme, :textTheme) = Theme.of(context);
    final onAnswer = this.onAnswer;
    final accept = FilledButton(
      onPressed: onAnswer == null ? null : () => onAnswer(true),
      // As high as the other one.
      style: FilledButton.styleFrom(
        minimumSize: const Size.square(AppSize.touchTarget),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
      ),
      child: Text(
        texts.pairsAccept,
        semanticsLabel: '${texts.pairsAccept}: $login',
      ),
    );
    final decline = SecondaryButton(
      label: texts.pairsDecline,
      semanticsLabel: '${texts.pairsDecline}: $login',
      onPressed: onAnswer == null ? null : () => onAnswer(false),
    );

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpace.inline,
        children: [
          MergeSemantics(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  breakableLogin(login),
                  semanticsLabel: login,
                  style: textTheme.titleMedium,
                ),
                WholeWords(texts.pairsReceived, style: textTheme.titleMedium!),
              ],
            ),
          ),
          Text(
            texts.pairsReceivedText,
            style: textTheme.bodyMedium?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
          ?refusal,

          // In a column when half of the card is not enough for a label. The
          // first one is not longer than the second.
          LayoutBuilder(
            builder: (context, constraints) =>
                decline.widthIn(context) * 2 + AppSpace.inline <=
                    constraints.maxWidth
                ? Row(
                    spacing: AppSpace.inline,
                    children: [
                      Expanded(child: AtMost.of(accept)),
                      Expanded(child: decline),
                    ],
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: AppSpace.inline,
                    children: [AtMost.of(accept), decline],
                  ),
          ),
        ],
      ),
    );
  }
}

/// An invitation of this user: it waits, or the other one has declined it.
class _SentCard extends StatelessWidget {
  const _SentCard({
    required this.pair,
    required this.sentOn,
    required this.refusal,
    required this.onAgain,
  });

  final Pair pair;
  final String sentOn;

  /// Of the last tap on "Invite again".
  final Widget? refusal;

  /// Null: disabled.
  final VoidCallback? onAgain;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final ThemeData(:colorScheme, :textTheme) = Theme.of(context);
    final login = partnerText(texts, pair);
    final isDeclined = pair.status == PairStatus.declined;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpace.betweenCards,
        children: [
          MergeSemantics(
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: AppSpace.inline,
              runSpacing: AppSpace.inline,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    WholeWords(login, style: textTheme.bodyLarge!),
                    Text(
                      isDeclined
                          ? texts.pairsSentOn(sentOn)
                          : texts.pairsSentWaiting(sentOn),
                      style: textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
                if (isDeclined)
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Pill(
                      label: texts.pairsDeclinedMark,
                      tone: Tone.warn,
                    ),
                  ),
              ],
            ),
          ),
          ?refusal,
          if (isDeclined)
            SecondaryButton(
              label: texts.pairsInviteAgain,
              semanticsLabel: '${texts.pairsInviteAgain}: $login',
              onPressed: onAgain,
            ),
        ],
      ),
    );
  }
}
