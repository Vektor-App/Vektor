import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/user_data.dart';
import '../accounts/account_form_screen.dart';
import '../empty_state.dart';
import '../section.dart';

/// Only the state without accounts so far, else what will be here.
class FeedSection extends StatelessWidget {
  const FeedSection({required this.data, required this.currency, super.key});

  final UserData data;

  /// The primary one.
  final Currency currency;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);

    return StreamBuilder(
      stream: data.accounts,
      builder: (context, snapshot) {
        final accounts = snapshot.data;
        if (accounts == null) return Section(title: texts.feed);

        if (accounts.isNotEmpty) {
          return Section(
            title: texts.feed,
            child: EmptyState(title: texts.feedSoon, text: texts.feedSoonText),
          );
        }

        return Section(
          title: texts.feedEmpty,
          child: EmptyState(
            title: texts.feedNoAccounts,
            text: texts.feedNoAccountsText,
            action: (
              label: texts.addAccount,
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) =>
                      AccountFormScreen(data: data, currency: currency),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
