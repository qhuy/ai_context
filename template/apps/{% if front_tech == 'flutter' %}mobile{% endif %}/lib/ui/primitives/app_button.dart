import 'package:flutter/widgets.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import 'package:app/ui/primitives/busy_mark.dart';
import 'package:app/ui/primitives/tokens.dart';

enum AppButtonVariant { primary, outline, destructive, ghost }

/// Button of the app: a shadcn_ui button at least 48 points high, announced
/// as a button with its label; [busy] disables it and shows a progress mark.
class AppButton extends StatelessWidget {
  const AppButton({
    required this.label,
    required this.onPressed,
    this.variant = AppButtonVariant.primary,
    this.busy = false,
    this.icon,
    this.expand = false,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;
  final AppButtonVariant variant;
  final bool busy;
  final IconData? icon;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null && !busy;
    final leading = busy
        ? const BusyMark()
        : (icon == null ? null : Icon(icon, size: Space.md));
    final child = Text(label);
    final width = expand ? double.infinity : null;
    final button = switch (variant) {
      AppButtonVariant.primary => ShadButton(
        onPressed: enabled ? onPressed : null,
        enabled: enabled,
        height: Space.tapTarget,
        width: width,
        leading: leading,
        child: child,
      ),
      AppButtonVariant.outline => ShadButton.outline(
        onPressed: enabled ? onPressed : null,
        enabled: enabled,
        height: Space.tapTarget,
        width: width,
        leading: leading,
        child: child,
      ),
      AppButtonVariant.destructive => ShadButton.destructive(
        onPressed: enabled ? onPressed : null,
        enabled: enabled,
        height: Space.tapTarget,
        width: width,
        leading: leading,
        child: child,
      ),
      AppButtonVariant.ghost => ShadButton.ghost(
        onPressed: enabled ? onPressed : null,
        enabled: enabled,
        height: Space.tapTarget,
        width: width,
        leading: leading,
        child: child,
      ),
    };
    return ConstrainedBox(
      constraints: const BoxConstraints(
        minHeight: Space.tapTarget,
        minWidth: Space.tapTarget,
      ),
      child: button,
    );
  }
}
