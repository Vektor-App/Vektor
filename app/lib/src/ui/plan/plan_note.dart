import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../day_text.dart';
import '../screen_layout.dart';
import '../tone.dart';
import '../warning_block.dart';
import '../leave_form_screen.dart';

/// The refusal of a change of something that another device has deleted.
Widget? planRefusal(AppLocalizations texts, DomainError error) =>
    error.code == DomainErrorCode.notFound
    ? Semantics(
        liveRegion: true,
        child: WarningBlock(
          tone: Tone.bad,
          title: texts.planGone,
          text: texts.planGoneText,
        ),
      )
    : null;

/// After a lost answer to something new or to a change, see
/// [CommandForm.unconfirmedText].
String planUnconfirmed(AppLocalizations texts, {required bool isNew}) =>
    isNew ? texts.planUnconfirmed : texts.transactionUnconfirmed;

/// See [CommandForm.unconfirmedLeave].
WidgetBuilder planLeave(AppLocalizations texts, {required bool isNew}) =>
    (_) => LeaveFormScreen(
      warning: isNew ? texts.potLeaveWarning : texts.payoutChangeLeave,
      text: texts.accountLeaveWarningText,
    );

/// An item that is deleted on [day].
class PlannedDeletion extends StatelessWidget {
  const PlannedDeletion({required this.day, required this.today, super.key});

  final LocalDate day;
  final LocalDate today;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);

    return WarningBlock(
      tone: Tone.info,
      title: texts.planDeletedFrom(dayText(context, day, today: today)),
      text: texts.planDeletedFromText,
    );
  }
}

/// Instead of a form whose answer was lost, when the data shows that it has done
/// its work. Closes with true.
class DoneScreen extends StatelessWidget {
  const DoneScreen({required this.title, required this.text, super.key});

  final String title;
  final String text;

  @override
  Widget build(BuildContext context) {
    void close() => Navigator.of(context).pop(true);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) close();
      },
      child: ScreenLayout(
        header: BackHeader(title: title, onBack: close),
        children: [
          Semantics(
            liveRegion: true,
            child: WarningBlock(tone: Tone.ok, title: text),
          ),
        ],
      ),
    );
  }
}
