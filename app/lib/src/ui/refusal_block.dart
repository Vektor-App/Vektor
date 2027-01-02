import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../l10n/app_localizations.dart';
import 'seen_whole.dart';
import 'tone.dart';
import 'warning_block.dart';

/// Why the server has not done what was asked. The screens show the refusals of
/// their own fields themselves.
class RefusalBlock extends StatelessWidget {
  const RefusalBlock({
    required this.code,
    this.params = const {},
    this.unavailableText,
    super.key,
  });

  final DomainErrorCode code;

  /// Of the error.
  final Map<String, Object?> params;

  /// Under the title instead of the usual text.
  final String? unavailableText;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final (tone, title, text) = switch (code) {
      DomainErrorCode.serverUnavailable => (
        Tone.warn,
        texts.serverUnavailable,
        unavailableText ?? texts.serverUnavailableShort,
      ),
      DomainErrorCode.serverTooOld => (
        Tone.warn,
        texts.serverTooOld,
        texts.serverTooOldText,
      ),
      DomainErrorCode.loginBusy => (
        Tone.warn,
        texts.serverBusy,
        unavailableText ?? texts.serverBusyText,
      ),
      DomainErrorCode.connectionNeeded => (
        Tone.warn,
        texts.connectionNeeded,
        unavailableText,
      ),
      DomainErrorCode.closedPeriodsNotRewritten => (
        Tone.bad,
        texts.planClosed,
        texts.planClosedText,
      ),
      DomainErrorCode.alreadyReviewed => (
        Tone.bad,
        texts.alreadyReviewed,
        texts.alreadyReviewedText,
      ),
      DomainErrorCode.accountArchived => (
        Tone.bad,
        texts.paidArchived,
        texts.paidArchivedText,
      ),
      DomainErrorCode.goalDateInPast => (Tone.bad, texts.potDatePassed, null),
      DomainErrorCode.needsSavingsAccount => (
        Tone.bad,
        texts.savingsNoAccount,
        null,
      ),
      DomainErrorCode.moduleDisabled => (
        Tone.bad,
        switch (params['module']) {
          'debts' => texts.moduleOff(texts.debts),
          'secondCurrency' => texts.moduleOff(texts.secondCurrency),
          'sharedExpenses' => texts.moduleOff(texts.sharedExpenses),
          'scenarios' => texts.moduleOff(texts.scenarios),
          _ => texts.moduleOffRefusal,
        },
        texts.moduleOffText,
      ),
      DomainErrorCode.sharesMismatch => (Tone.bad, texts.sharesMismatch, null),
      DomainErrorCode.pairBroken => (
        Tone.bad,
        texts.pairBroken,
        texts.pairBrokenText,
      ),
      _ => (Tone.bad, texts.requestRefused, unavailableText),
    };

    return SeenWhole(
      child: Semantics(
        liveRegion: true,
        child: WarningBlock(tone: tone, title: title, text: text),
      ),
    );
  }
}

/// The end of a lock on the clock of the device, from the params of
/// `loginLocked`.
DateTime lockedUntil(DomainError error) =>
    DateTime.parse(error.params['until']! as String).toLocal();
