import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';
import 'package:vektor_sync/vektor_sync.dart';

import '../../l10n/app_localizations.dart';
import '../local/auth.dart';
import '../local/settings.dart';
import 'app_scope.dart';
import 'card_columns.dart';
import 'main_screen.dart';
import 'more/sign_out_screen.dart';
import 'notifications/connect_screen.dart';
import 'refusal_block.dart';
import 'setup/setup_screen.dart';
import 'theme.dart';

/// The setup until it is done, then the main screen.
class HomeView extends StatelessWidget {
  const HomeView({required this.session, required this.settings, super.key});

  final Session session;

  /// Null until the first sync.
  final Settings? settings;

  @override
  Widget build(BuildContext context) => switch (settings) {
    null => _LoadingScreen(session: session),
    final settings when settings.openStep == SetupStep.done => MainScreen(
      session: session,
      settings: settings,
    ),
    final settings => SetupScreen(
      data: session.data,
      settings: settings,
      onConnect: switch (AppScope.of(context).notifications) {
        null => null,
        final channel => () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => ConnectScreen(
              session: session,
              currency: settings.primaryCurrency!,
              channel: channel,
              isSetup: true,
            ),
          ),
        ),
      },
    ),
  };
}

/// Before the first sync.
class _LoadingScreen extends StatelessWidget {
  const _LoadingScreen({required this.session});

  final Session session;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpace.screenEdge),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: AtMost.field),
            child: Column(
              spacing: AppSpace.betweenCards,
              children: [
                const CircularProgressIndicator(),
                Text(
                  AppLocalizations.of(context).devicesLoading,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                StreamBuilder<SyncStatus>(
                  stream: session.engine.status,
                  builder: (context, snapshot) => snapshot.data?.online ?? true
                      ? const SizedBox()
                      : const RefusalBlock(
                          code: DomainErrorCode.serverUnavailable,
                        ),
                ),
                TextButton(
                  onPressed: () => signOut(context),
                  child: Text(AppLocalizations.of(context).signOut),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
