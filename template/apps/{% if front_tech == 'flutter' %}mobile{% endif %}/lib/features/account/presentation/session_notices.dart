import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:app/core/auth/auth_providers.dart';
import 'package:app/features/account/application/account_providers.dart';
import 'package:app/l10n/app_localizations.dart';
import 'package:app/ui/common/message_panel.dart';
import 'package:app/ui/primitives/tokens.dart';

/// Shown on the sign-in screen after a session ended: the deletion of the
/// account could not be confirmed, or the device kept the ended session.
class SessionNotices extends ConsumerWidget {
  const SessionNotices({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final action = ref.watch(accountActionProvider);
    final pending = ref.watch(
      sessionStateProvider.select((s) => s.purgePending),
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (action is AccountDeletionUnknown) ...[
          MessagePanel(message: l10n.accountDeleteUnknown, isError: true),
          const SizedBox(height: Space.md),
        ],
        if (pending) ...[
          MessagePanel(
            message: l10n.accountPurgePendingTitle,
            detail: l10n.accountPurgePendingDescription,
            isError: true,
            actionLabel: l10n.accountPurgeRetry,
            onAction: () =>
                ref.read(accountActionProvider.notifier).retryPurge(),
          ),
          const SizedBox(height: Space.md),
        ],
      ],
    );
  }
}
