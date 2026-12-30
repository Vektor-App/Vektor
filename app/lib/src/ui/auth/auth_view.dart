import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/auth.dart';
import '../../local/settings.dart';
import '../app_scope.dart';
import '../home_view.dart';
import '../more/sign_out_screen.dart';
import '../start_error_screen.dart';
import '../theme.dart';
import 'new_password_screen.dart';
import 'sign_in_screen.dart';

typedef AppBuilder = Widget Function(Key key, Locale? locale, Widget home);

/// The app of the current [AuthState].
class AuthView extends StatelessWidget {
  const AuthView({required this.app, super.key});

  /// Builds the app around its first screen.
  final AppBuilder app;

  @override
  Widget build(BuildContext context) {
    final auth = AppScope.of(context).auth;

    return StreamBuilder(
      stream: auth.states,
      initialData: auth.state,
      builder: (context, snapshot) {
        final state = snapshot.requireData;

        // The key closes every screen that was opened in the state before.
        final key = ObjectKey(state);

        final session = switch (state) {
          SignedIn(:final session) ||
          PasswordChangeNeeded(:final session) ||
          SignOutStopped(:final session?) => session,
          _ => null,
        };
        if (session == null) return app(key, null, _screen(auth, state, null));

        // In the language of the account.
        return StreamBuilder(
          key: key,
          stream: session.data.settings,
          builder: (context, snapshot) {
            final settings = snapshot.data;
            final language = settings?.language;

            return app(
              key,
              language == null ? null : Locale(language.name),
              _screen(auth, state, settings),
            );
          },
        );
      },
    );
  }

  /// [settings] is null until they are read.
  Widget _screen(
    Auth auth,
    AuthState state,
    Settings? settings,
  ) => switch (state) {
    SignedIn(:final session) => HomeView(session: session, settings: settings),
    StartFailed(:final error, :final canSignOut) => StartErrorScreen(
      error: error,
      canSignOut: canSignOut,
    ),
    SignedOut(:final serverUrl, :final login, :final isDeleted) => SignInScreen(
      serverUrl: serverUrl,
      login: login,
      isDeleted: isDeleted,
      webOrigin: kIsWeb ? Uri.base.origin : null,
    ),
    PasswordChangeNeeded(:final temporaryPassword) => NewPasswordScreen.forced(
      temporaryPassword: temporaryPassword,
    ),
    SignOutStopped(:final count) => SignOutScreen(
      count: count,
      onStay: auth.staySignedIn,
    ),
    SigningOut(:final isDeleting) => _SigningOutScreen(isDeleting: isDeleting),
    WipeFailed() => _WipeFailedScreen(
      onRetry: () => auth.signOut(confirmedUnsent: true),
    ),
  };
}

/// A record that is being sent gets its answer first, so it can take a while.
class _SigningOutScreen extends StatelessWidget {
  const _SigningOutScreen({required this.isDeleting});

  final bool isDeleting;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);

    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpace.screenEdge),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            spacing: AppSpace.betweenCards,
            children: [
              const CircularProgressIndicator(),
              Text(
                isDeleting ? texts.deleteRunning : texts.signOutRunning,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              Text(texts.signOutRunningText, textAlign: TextAlign.center),
            ],
          ),
        ),
      ),
    );
  }
}

class _WipeFailedScreen extends StatelessWidget {
  const _WipeFailedScreen({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);

    return ProblemScreen(
      title: texts.wipeErrorTitle,
      text: texts.wipeErrorText,
      actions: [TextButton(onPressed: onRetry, child: Text(texts.tryAgain))],
    );
  }
}
