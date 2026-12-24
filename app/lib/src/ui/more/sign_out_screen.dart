import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/sign_out.dart';
import '../app_scope.dart';
import '../screen_layout.dart';
import '../tone.dart';
import '../warning_block.dart';

/// Signs out at once, or asks first when records would be lost.
Future<void> signOut(BuildContext context) async {
  try {
    await AppScope.of(context).auth.signOut(confirmedUnsent: false);
  } on UnsentRecords catch (unsent) {
    // Not open yet by a second press.
    if (!context.mounted || !(ModalRoute.of(context)?.isCurrent ?? false)) {
      return;
    }

    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SignOutScreen(count: unsent.count),
      ),
    );
  }
}

class SignOutScreen extends StatelessWidget {
  const SignOutScreen({required this.count, this.onStay, super.key});

  /// Of the unsent records, null if it is not known.
  final int? count;

  /// Closes the screen by default.
  final VoidCallback? onStay;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final count = this.count;
    final onStay = this.onStay ?? () => Navigator.of(context).pop();

    return ScreenLayout(
      header: BackHeader(title: texts.signOutTitle, onBack: onStay),
      actions: [
        MainButton(
          label: texts.signOutAction,
          onPressed: () =>
              AppScope.of(context).auth.signOut(confirmedUnsent: true),
          isDestructive: true,
        ),
        TextButton(onPressed: onStay, child: Text(texts.signOutStay)),
      ],
      children: [
        WarningBlock(
          tone: Tone.bad,
          title: count == null
              ? texts.signOutUnknown
              : texts.signOutUnsent(count),
          text: count == null
              ? texts.signOutUnknownText
              : texts.signOutUnsentText,
        ),
      ],
    );
  }
}
