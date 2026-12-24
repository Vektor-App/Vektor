import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/user_data.dart';
import '../screen_layout.dart';
import 'payout_form.dart';

/// The payouts of a user who has left them for later in the setup.
class PayoutSetupScreen extends StatelessWidget {
  const PayoutSetupScreen({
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
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);

    return PayoutForm(
      data: data,
      currency: currency,
      timeZone: timeZone,
      header: (_) => BackHeader(title: texts.setupIncome),
    );
  }
}
