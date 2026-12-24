import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/auth.dart';
import '../app_scope.dart';
import '../main_screen.dart';
import '../more/sign_out_screen.dart';
import '../start_error_screen.dart';
import '../theme.dart';
import 'new_password_screen.dart';
import 'sign_in_screen.dart';

/// The app of the current [AuthState].
class AuthView extends StatelessWidget {
  const AuthView({required this.app, super.key});

  /// Builds the app around its first screen.
  final Widget Function(Key key, Widget home) app;

  @override
  Widget build(BuildContext context) {
    final auth = AppScope.of(context).auth;

    return StreamBuilder(
      stream: auth.states,
      initialData: auth.state,
      builder: (context, snapshot) {
        final state = snapshot.requireData;

        // The key closes every screen that was opened in the state before.
        return app(ObjectKey(state), _screen(auth, state));
      },
    );
  }

  Widget _screen(Auth auth, AuthState state) => switch (state) {
    StartFailed(:final error, :final canSignOut) => StartErrorScreen(
      error: error,
      canSignOut: canSignOut,
    ),
    SignedOut(:final serverUrl, :final login) => SignInScreen(
      serverUrl: serverUrl,
      login: login,
      webOrigin: kIsWeb ? Uri.base.origin : null,
    ),
    PasswordChangeNeeded(:final temporaryPassword) => NewPasswordScreen.forced(
      temporaryPassword: temporaryPassword,
    ),
    SignedIn(:final session) => MainScreen(session: session),
    SignOutStopped(:final count) => SignOutScreen(
      count: count,
      onStay: auth.staySignedIn,
    ),
    SigningOut() => const _SigningOutScreen(),
    WipeFailed() => _WipeFailedScreen(
      onRetry: () => auth.signOut(confirmedUnsent: true),
    ),
  };
}

/// A record that is being sent gets its answer first, so it can take a while.
class _SigningOutScreen extends StatelessWidget {
  const _SigningOutScreen();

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
                texts.signOutRunning,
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
