import 'package:flutter/widgets.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import 'package:app/ui/primitives/tokens.dart';

/// Page of the app: background of the theme, safe areas, a header with the
/// title (announced as a header) and its actions, then the body, centred and
/// limited in width on a tablet. The body ends above the on-screen keyboard,
/// so that a form can still be scrolled to its last field and its buttons.
class AppPage extends StatelessWidget {
  const AppPage({
    required this.title,
    required this.body,
    this.actions = const [],
    this.leading,
    super.key,
  });

  final String title;
  final Widget body;
  final List<Widget> actions;
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    final theme = ShadTheme.of(context);
    final start = leading;
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    return ColoredBox(
      color: theme.colorScheme.background,
      child: Padding(
        padding: EdgeInsets.only(bottom: keyboard),
        child: SafeArea(
          bottom: keyboard == 0,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: Space.contentWidth),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      Space.md,
                      Space.md,
                      Space.md,
                      Space.sm,
                    ),
                    child: Row(
                      children: [
                        ?start,
                        Expanded(
                          child: Semantics(
                            header: true,
                            child: Text(title, style: theme.textTheme.h3),
                          ),
                        ),
                        ...actions,
                      ],
                    ),
                  ),
                  const ShadSeparator.horizontal(),
                  Expanded(child: body),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
