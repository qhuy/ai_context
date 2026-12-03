import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import 'package:app/features/account/application/account_providers.dart';
import 'package:app/features/account/presentation/account_texts.dart';
import 'package:app/features/account/presentation/session_notices.dart';
import 'package:app/l10n/app_localizations.dart';
import 'package:app/ui/common/message_panel.dart';
import 'package:app/ui/partials/app_page.dart';
import 'package:app/ui/primitives/app_button.dart';
import 'package:app/ui/primitives/tokens.dart';

/// Public zone: the sign-in opens in the system browser (AUT-5).
class SignInScreen extends ConsumerWidget {
  const SignInScreen({super.key});

  static const path = '/sign-in';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = ShadTheme.of(context);
    final action = ref.watch(accountActionProvider);
    final busy = action is AccountSigningIn;
    final failure = action is AccountFailed
        ? accountErrorText(l10n, action.error)
        : null;
    return AppPage(
      title: l10n.accountSignInTitle,
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(Space.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l10n.accountSignInDescription, style: theme.textTheme.p),
            const SizedBox(height: Space.lg),
            const SessionNotices(),
            if (failure != null) ...[
              MessagePanel(
                message: failure.message,
                reference: failure.reference,
                isError: true,
              ),
              const SizedBox(height: Space.md),
            ],
            AppButton(
              label: busy
                  ? l10n.accountSignInProgress
                  : l10n.accountSignInButton,
              busy: busy,
              expand: true,
              icon: LucideIcons.logIn,
              onPressed: () =>
                  ref.read(accountActionProvider.notifier).signIn(),
            ),
          ],
        ),
      ),
    );
  }
}
