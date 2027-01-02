import 'package:material_ui/material_ui.dart' hide Chip;
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/settings.dart';
import '../../local/user_data.dart';
import '../app_card.dart';
import '../card_columns.dart';
import '../chip.dart';
import '../chip_field.dart';
import '../command_form.dart';
import '../done_message.dart';
import '../labeled_field.dart';
import '../screen_layout.dart';
import '../settings/currency_field.dart';
import '../theme.dart';
import 'pair_text.dart';
import 'pairs_off_block.dart';

/// Asks another user of the server to keep shared expenses together (UC-22).
class InviteScreen extends StatefulWidget {
  const InviteScreen({required this.data, super.key});

  final UserData data;

  @override
  State<InviteScreen> createState() => _InviteScreenState();
}

class _InviteScreenState extends State<InviteScreen> {
  final _login = TextEditingController();

  /// The second currency is chosen, not the main one.
  var _isSecond = false;

  /// Of what was sent last, at the field that it is about.
  String? _refusal;

  @override
  void dispose() {
    _login.dispose();
    super.dispose();
  }

  Future<void> _send(Command command, {required bool hasChoice}) async {
    final texts = AppLocalizations.of(context);
    final InvitePartner(:login, :currency) = command as InvitePartner;
    _refusal = null;

    try {
      await widget.data.submit(command);
    } on DomainError catch (error) {
      final refusal = pairRefusalText(
        texts,
        error,
        login,
        currency: currency!,
        isInList: false,
        hasChoice: hasChoice,
      );
      if (refusal == null || !mounted) rethrow;

      setState(() => _refusal = refusal);

      // Shown at the field.
      throw DomainError.invalidPayload(
        error.params['reason'] == InvitationRefusal.currency.name
            ? 'payload.currency'
            : 'payload.login',
      );
    }
  }

  @override
  Widget build(BuildContext context) => StreamBuilder(
    stream: widget.data.settings,
    builder: (_, settings) => StreamBuilder(
      stream: widget.data.engine.status,
      builder: (context, status) => _build(
        context,
        settings.data,
        isOffline: !(status.data?.online ?? true),
      ),
    ),
  );

  Widget _build(
    BuildContext context,
    Settings? settings, {
    required bool isOffline,
  }) {
    final texts = AppLocalizations.of(context);
    final primary = settings?.primaryCurrency;

    if (settings == null || primary == null) {
      return ScreenLayout(
        header: BackHeader(title: texts.pairsInvite),
        children: [AppCard(child: Text(texts.devicesLoading))],
      );
    }

    final data = widget.data;
    final isOff = !settings.hasSharedExpenses;
    // Null also while its module is off.
    final second = settings.second?.currency;
    final isSecond = _isSecond && second != null;
    final currency = isSecond ? second : primary;
    final login = _login.text.trim();
    final missing = isOffline
        ? texts.connectionNeeded
        : login.isEmpty
        ? texts.loginMissing
        : null;

    return CommandForm(
      data: data,
      command: missing == null
          ? (id) => InvitePartner(id, login: login, currency: currency)
          : null,
      missing: isOff ? texts.moduleOff(texts.sharedExpenses) : missing,
      moduleOff: isOff ? [PairsOffBlock(data: data)] : null,
      send: (command) => _send(command, hasChoice: second != null),
      header: (_) => BackHeader(
        title: texts.pairsInvite,
        onBack: () => Navigator.of(context).maybePop(),
      ),
      label: texts.pairsInviteSend,
      runningLabel: texts.saving,
      fieldErrors: {
        'login': _refusal ?? texts.pairsUserNotFound,
        'currency': ?_refusal,
      },
      onDone: () => closeWith(context, texts.pairsInviteSent),
      builder: (errorOf, submit) => [
        AppCard(
          child: CardFields(
            children: [
              LabeledField(
                label: texts.pairsInviteLogin,
                controller: _login,
                hint: texts.pairsInviteHint,
                error: errorOf('login'),
                textInputAction: TextInputAction.done,
                isVerbatim: true,
                onChanged: (_) => setState(() {}),
                onSubmitted: (_) => submit(),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: AppSpace.inline,
                children: [
                  ChipField(
                    label: texts.pairsCurrency,
                    chips: [
                      if (second == null)
                        Text(texts.pairsLedgerIn(primary.code))
                      else
                        for (final (one, isChosen) in [
                          (primary, !isSecond),
                          (second, isSecond),
                        ])
                          Chip(
                            label: currencyName(one.code),
                            isSelected: isChosen,
                            onTap: () =>
                                setState(() => _isSecond = one == second),
                          ),
                    ],
                    hint: isSecond ? texts.pairsSecond : null,
                    error: errorOf('currency'),
                  ),
                  Text(
                    texts.pairsCurrencyFinal,
                    style: Theme.of(context).textTheme.bodyMedium
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}
