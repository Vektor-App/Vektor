import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/user_data.dart';
import '../app_card.dart';
import '../command_form.dart';
import '../done_message.dart';
import '../labeled_field.dart';
import '../screen_layout.dart';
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

  /// Of the login that was sent last.
  String? _refusal;

  @override
  void dispose() {
    _login.dispose();
    super.dispose();
  }

  Future<void> _send(Command command) async {
    final texts = AppLocalizations.of(context);

    try {
      await widget.data.submit(command);
    } on DomainError catch (error) {
      final refusal = pairRefusalText(
        texts,
        error,
        (command as InvitePartner).login,
        isInList: false,
      );
      if (refusal == null || !mounted) rethrow;

      setState(() => _refusal = refusal);

      // Shown at the field.
      throw DomainError.invalidPayload('payload.login');
    }
  }

  @override
  Widget build(BuildContext context) => StreamBuilder(
    stream: widget.data.settings,
    builder: (_, settings) => StreamBuilder(
      stream: widget.data.engine.status,
      builder: (context, status) => _build(
        context,
        isOffline: !(status.data?.online ?? true),
        isOff: settings.data?.hasSharedExpenses == false,
      ),
    ),
  );

  Widget _build(
    BuildContext context, {
    required bool isOffline,
    required bool isOff,
  }) {
    final texts = AppLocalizations.of(context);
    final data = widget.data;
    final login = _login.text.trim();
    final missing = isOffline
        ? texts.connectionNeeded
        : login.isEmpty
        ? texts.loginMissing
        : null;

    return CommandForm(
      data: data,
      command: missing == null ? (id) => InvitePartner(id, login: login) : null,
      missing: isOff ? texts.moduleOff(texts.sharedExpenses) : missing,
      moduleOff: isOff ? [PairsOffBlock(data: data)] : null,
      send: _send,
      header: (_) => BackHeader(
        title: texts.pairsInvite,
        onBack: () => Navigator.of(context).maybePop(),
      ),
      label: texts.pairsInviteSend,
      runningLabel: texts.saving,
      fieldErrors: {'login': _refusal ?? texts.pairsUserNotFound},
      onDone: () => closeWith(context, texts.pairsInviteSent),
      builder: (errorOf, submit) => [
        AppCard(
          child: LabeledField(
            label: texts.pairsInviteLogin,
            controller: _login,
            hint: texts.pairsInviteHint,
            error: errorOf('login'),
            textInputAction: TextInputAction.done,
            isVerbatim: true,
            onChanged: (_) => setState(() {}),
            onSubmitted: (_) => submit(),
          ),
        ),
      ],
    );
  }
}
