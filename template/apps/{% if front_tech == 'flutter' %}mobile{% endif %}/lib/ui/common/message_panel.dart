import 'package:flutter/widgets.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import 'package:app/l10n/app_localizations.dart';
import 'package:app/ui/primitives/app_button.dart';
import 'package:app/ui/primitives/tokens.dart';

/// A message in place of content: an error (with the support reference given
/// by the server when there is one) or an empty state, and one action.
class MessagePanel extends StatelessWidget {
  const MessagePanel({
    required this.message,
    this.detail,
    this.reference,
    this.actionLabel,
    this.onAction,
    this.isError = false,
    super.key,
  });

  final String message;

  /// A sentence under the message.
  final String? detail;

  /// Request identifier given by the server, shown for support.
  final String? reference;
  final String? actionLabel;
  final VoidCallback? onAction;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final id = reference;
    final label = actionLabel;
    final lines = [?detail, if (id != null) l10n.commonSupportReference(id)];
    final description = lines.isEmpty ? null : Text(lines.join('\n'));
    final alert = isError
        ? ShadAlert.destructive(
            icon: const Icon(LucideIcons.circleAlert),
            title: Text(message),
            description: description,
          )
        : ShadAlert(
            icon: const Icon(LucideIcons.info),
            title: Text(message),
            description: description,
          );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(liveRegion: isError, container: true, child: alert),
        if (label != null && onAction != null) ...[
          const SizedBox(height: Space.md),
          AppButton(
            label: label,
            onPressed: onAction,
            variant: AppButtonVariant.outline,
          ),
        ],
      ],
    );
  }
}
