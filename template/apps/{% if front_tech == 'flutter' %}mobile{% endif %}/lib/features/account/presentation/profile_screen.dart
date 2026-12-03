import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import 'package:app/core/auth/auth_providers.dart';
import 'package:app/features/account/application/account_providers.dart';
import 'package:app/features/account/domain/account.dart';
import 'package:app/features/account/presentation/account_texts.dart';
import 'package:app/l10n/app_localizations.dart';
import 'package:app/ui/common/message_panel.dart';
import 'package:app/ui/common/state_view.dart';
import 'package:app/ui/partials/app_page.dart';
import 'package:app/ui/primitives/app_button.dart';
import 'package:app/ui/primitives/tokens.dart';

/// Profile (loading, error, success) and account deletion; the sign-out stays
/// at hand whatever the state of the profile, so that a session whose profile
/// cannot be read can still be ended.
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  static const path = '/profile';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final epoch = ref.watch(sessionEpochProvider);
    final profile = ref.watch(profileProvider(epoch));
    return AppPage(
      title: l10n.accountProfileTitle,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: StateView<Account>(
              value: profile,
              errorText: (error) => accountErrorText(l10n, error),
              onRetry: () => ref.invalidate(profileProvider(epoch)),
              data: (account) => _Profile(account: account),
            ),
          ),
          const _SessionBar(),
        ],
      ),
    );
  }
}

class _Profile extends ConsumerWidget {
  const _Profile({required this.account});

  final Account account;

  Future<void> _confirmDeletion(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showShadDialog<bool>(
      context: context,
      builder: (context) => ShadDialog.alert(
        title: Text(l10n.accountDeleteConfirmTitle),
        description: Text(l10n.accountDeleteConfirmDescription),
        actions: [
          AppButton(
            label: l10n.commonCancel,
            variant: AppButtonVariant.outline,
            onPressed: () => Navigator.of(context).pop(false),
          ),
          AppButton(
            label: l10n.accountDeleteConfirmButton,
            variant: AppButtonVariant.destructive,
            onPressed: () => Navigator.of(context).pop(true),
          ),
        ],
      ),
    );
    if (confirmed ?? false) {
      await ref.read(accountActionProvider.notifier).deleteAccount();
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final action = ref.watch(accountActionProvider);
    final busy = action is AccountSigningOut || action is AccountDeleting;
    final roles = account.roles.isEmpty
        ? l10n.accountNoRole
        : l10n.accountRoles(account.roles.join(', '));
    return SingleChildScrollView(
      padding: const EdgeInsets.all(Space.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ShadCard(
            title: Text(l10n.accountMemberSince(account.createdAt.toLocal())),
            description: Text(roles),
          ),
          const SizedBox(height: Space.lg),
          AppButton(
            label: action is AccountDeleting
                ? l10n.accountDeleteProgress
                : l10n.accountDeleteButton,
            icon: LucideIcons.trash2,
            variant: AppButtonVariant.destructive,
            expand: true,
            busy: action is AccountDeleting,
            onPressed: busy ? null : () => _confirmDeletion(context, ref),
          ),
        ],
      ),
    );
  }
}

/// What failed last (sign-out or deletion) and the sign-out, always shown.
class _SessionBar extends ConsumerWidget {
  const _SessionBar();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final action = ref.watch(accountActionProvider);
    final busy = action is AccountSigningOut || action is AccountDeleting;
    final failure = action is AccountFailed
        ? accountErrorText(l10n, action.error)
        : null;
    return Padding(
      padding: const EdgeInsets.all(Space.md),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (failure != null) ...[
            MessagePanel(
              message: failure.message,
              reference: failure.reference,
              isError: true,
            ),
            const SizedBox(height: Space.md),
          ],
          AppButton(
            label: l10n.accountSignOutButton,
            icon: LucideIcons.logOut,
            variant: AppButtonVariant.outline,
            expand: true,
            busy: action is AccountSigningOut,
            onPressed: busy
                ? null
                : () => ref.read(accountActionProvider.notifier).signOut(),
          ),
        ],
      ),
    );
  }
}
