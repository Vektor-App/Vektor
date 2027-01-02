import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/pair.dart';
import '../../local/settings.dart';
import '../../local/time_zone.dart';
import '../../local/user_data.dart';
import '../app_card.dart';
import '../card_columns.dart';
import '../day_text.dart';
import '../empty_state.dart';
import '../entry.dart';
import '../feed/feed_builder.dart';
import '../feed/feed_notes.dart';
import '../ledger/ledger_screen.dart';
import '../money_text.dart';
import '../pill.dart';
import '../refusal_block.dart';
import '../screen_layout.dart';
import '../seen_whole.dart';
import '../settings/settings_screen.dart';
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

  Future<void> _handleSettings() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SettingsScreen(data: widget.data),
      ),
    );

    // The reason of the last refusal can be gone now.
    if (mounted) setState(() => _tapped = null);
  }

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
      (id) => AnswerInvitation(
        id,
        pairId: pair.id,
        accept: accept,
        currency: pair.currency,
      ),
      accept
          ? texts.pairsAccepted(partnerText(texts, pair))
          : texts.pairsDeclined,
    );
  }

  void _handleAgain(Pair pair) => _send(
    pair,
    (id) => InvitePartner(id, login: pair.partner!, currency: pair.currency),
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
            : StreamBuilder(
                stream: widget.data.secondCurrencyUse,
                builder: (context, use) => _build(
                  context,
                  settings.data,
                  pairs.data,
                  shown,
                  isSecondFixed: switch (use.data) {
                    (:final hasAccount, :final pair) =>
                      hasAccount || pair != null,
                    null => false,
                  },
                ),
              ),
      ),
    ),
  );

  Widget _build(
    BuildContext context,
    Settings? settings,
    List<Pair>? pairs,
    FeedData? shown, {
    // The second currency cannot be changed.
    required bool isSecondFixed,
  }) {
    final texts = AppLocalizations.of(context);
    final header = BackHeader(
      title: texts.sharedExpenses,
      subtitle: texts.pairsText,
    );

    if (settings == null || pairs == null || shown == null) {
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
          : _Refusal(
              error: error!,
              pair: tapped,
              hasChoice: settings.hasSecondCurrency,
              fixedSecond:
                  isSecondFixed && settings.secondCurrency != tapped.currency
                  ? settings.secondCurrency
                  : null,
              onSettings: _handleSettings,
            );
      final isChanged =
          error?.params['reason'] == InvitationRefusal.changed.name;

      // Not when the data shows that the tap has done its work, or that another
      // device did.
      Widget? refusalOf(Pair pair) =>
          pair.id == tapped?.id &&
              pair.status == tapped?.status &&
              (isChanged || pair.currency == tapped?.currency)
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
          // Also when the answer was given in another currency meanwhile.
          if (refusal != null &&
              pairs.every(
                (pair) => pair.id != tapped?.id || isChanged && pair.isLinked,
              ))
            refusal,
          for (final pair in received)
            _ReceivedCard(
              login: partnerText(texts, pair),
              currency: pair.currency,
              isSecond: pair.currency == settings.secondCurrency,
              onSettings: settings.hides(pair.currency)
                  ? _handleSettings
                  : null,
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
                      isHidden: settings.hides(pair.currency),
                      showsCode: showsLedgerCode(settings, pair.currency),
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
              showsCurrency: showsLedgerCode(settings, pair.currency),
              hasCurrency:
                  pair.currency == settings.primaryCurrency ||
                  pair.currency == settings.secondCurrency,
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
    required this.isHidden,
    required this.showsCode,
    required this.balance,
    required this.onTap,
  });

  final Pair pair;

  /// It is in the second currency, and that module is off.
  final bool isHidden;
  final bool showsCode;

  /// Null: nothing was recorded yet, or there are no numbers.
  final Money? balance;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final balance = isHidden ? null : this.balance;
    final isBroken = pair.status == PairStatus.broken;

    return Entry(
      title: partnerText(texts, pair),
      text: [
        if (isHidden)
          texts.ledgerHidden
        else if (balance != null)
          balance.minor == 0
              ? texts.ledgerSettled
              : balance.isNegative
              ? texts.ledgerYouOwe
              : texts.ledgerOwesYou
        else if (!isBroken)
          texts.pairsActive,
        if (isBroken) texts.pairsBroken,
      ].join(isHidden ? '\n' : ', '),
      value: balance == null
          ? null
          : (showsCode ? moneyCodeText : moneyText)(
              context,
              Money(balance.minor.abs(), balance.currency),
            ),
      onTap: onTap,
    );
  }
}

/// Why nothing came of the tap on the [pair].
class _Refusal extends StatelessWidget {
  const _Refusal({
    required this.error,
    required this.pair,
    required this.hasChoice,
    required this.fixedSecond,
    required this.onSettings,
  });

  final DomainError error;
  final Pair pair;

  /// This user has another currency to ask in.
  final bool hasChoice;

  /// The second currency of this user, when it cannot give way to the one of the
  /// ledger.
  final Currency? fixedSecond;
  final VoidCallback onSettings;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final title = pairRefusalText(
      texts,
      error,
      partnerText(texts, pair),
      currency: pair.currency,
      isInList: true,
      isInvited: pair.isReceived,
    );
    if (title == null) {
      return RefusalBlock(code: error.code, params: error.params);
    }

    final isCurrency =
        error.params['reason'] == InvitationRefusal.currency.name;
    final canAdd = isCurrency && pair.isReceived && fixedSecond == null;

    return SeenWhole(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpace.inline,
        children: [
          Semantics(
            liveRegion: true,
            child: WarningBlock(
              tone: Tone.bad,
              title: title,
              text: canAdd
                  ? texts.pairsOtherCurrencyText
                  : isCurrency && pair.isReceived
                  ? texts.pairsSecondFixed(fixedSecond!.code)
                  : isCurrency && hasChoice
                  ? texts.pairsInviteOther
                  : null,
            ),
          ),
          // Inside the block a long word would not fit.
          if (canAdd) _SettingsButton(onPressed: onSettings),
        ],
      ),
    );
  }
}

class _SettingsButton extends StatelessWidget {
  const _SettingsButton({required this.onPressed});

  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => Align(
    alignment: AlignmentDirectional.centerStart,
    child: TextButton(
      onPressed: onPressed,
      child: Text(AppLocalizations.of(context).connectOpenSettings),
    ),
  );
}

/// An invitation that waits for the answer of this user.
class _ReceivedCard extends StatelessWidget {
  const _ReceivedCard({
    required this.login,
    required this.currency,
    required this.isSecond,
    required this.onSettings,
    required this.refusal,
    required this.onAnswer,
  });

  final String login;

  /// Of the ledger.
  final Currency currency;

  /// It is the second one of this user.
  final bool isSecond;

  /// Opens the settings: the module of this currency is off, and without it the
  /// user cannot accept. Null: it is on.
  final VoidCallback? onSettings;

  /// Of the last answer.
  final Widget? refusal;

  /// Null: disabled.
  final ValueChanged<bool>? onAnswer;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final ThemeData(:colorScheme, :textTheme) = Theme.of(context);
    final onAnswer = this.onAnswer;
    final isOff = onSettings != null;
    final accept = FilledButton(
      onPressed: onAnswer == null || isOff ? null : () => onAnswer(true),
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
            texts.pairsLedgerIn(currency.code),
            style: textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w700),
          ),
          Text(
            [
              texts.pairsReceivedText,
              if (isSecond) texts.pairsSecond,
            ].join('\n'),
            style: textTheme.bodyMedium?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
          if (isOff) ...[
            Text(
              texts.pairsAcceptOff,
              style: textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            _SettingsButton(onPressed: onSettings),
          ],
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
    required this.showsCurrency,
    required this.hasCurrency,
    required this.refusal,
    required this.onAgain,
  });

  final Pair pair;
  final String sentOn;
  final bool showsCurrency;

  /// This user still has the currency of the ledger. Without it the same
  /// invitation cannot be sent again.
  final bool hasCurrency;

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
                    if (showsCurrency)
                      Text(
                        texts.pairsLedgerIn(pair.currency.code),
                        style: textTheme.bodyMedium,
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
          if (isDeclined && !hasCurrency)
            WholeWords(
              '${texts.pairsAgainGone(pair.currency.code)} '
              '${texts.pairsInviteOther}',
              style: textTheme.bodyMedium!,
            )
          else ...[
            ?refusal,
            if (isDeclined)
              SecondaryButton(
                label: texts.pairsInviteAgain,
                semanticsLabel: '${texts.pairsInviteAgain}: $login',
                onPressed: onAgain,
              ),
          ],
        ],
      ),
    );
  }
}
