import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import 'package:app/l10n/app_localizations.dart';
import 'package:app/ui/primitives/app_button.dart';
import 'package:app/ui/primitives/tokens.dart';

/// Authenticated zone: the page of the route, then the navigation bar.
class AppShell extends StatelessWidget {
  const AppShell({required this.location, required this.child, super.key});

  final String location;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = ShadTheme.of(context);
    return ColoredBox(
      color: theme.colorScheme.background,
      child: Column(
        children: [
          Expanded(child: child),
          const ShadSeparator.horizontal(margin: EdgeInsets.zero),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.all(Space.sm),
              child: Row(
                children: [
                  // example:begin
                  _Destination(
                    path: '/notes',
                    label: l10n.commonNavNotes,
                    icon: LucideIcons.notebookPen,
                    location: location,
                  ),
                  // example:end
                  _Destination(
                    path: '/profile',
                    label: l10n.commonNavProfile,
                    icon: LucideIcons.user,
                    location: location,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Destination extends StatelessWidget {
  const _Destination({
    required this.path,
    required this.label,
    required this.icon,
    required this.location,
  });

  final String path;
  final String label;
  final IconData icon;
  final String location;

  @override
  Widget build(BuildContext context) {
    final current = location.startsWith(path);
    return Expanded(
      child: Semantics(
        selected: current,
        child: AppButton(
          label: label,
          icon: icon,
          variant: current ? AppButtonVariant.primary : AppButtonVariant.ghost,
          onPressed: () => context.go(path),
        ),
      ),
    );
  }
}
