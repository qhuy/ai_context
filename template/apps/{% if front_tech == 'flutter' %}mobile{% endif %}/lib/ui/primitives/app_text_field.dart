import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import 'package:app/ui/primitives/tokens.dart';

/// Text field of the app: a shadcn_ui input with its visible label, announced
/// with that label, its error under it, at least 48 points high.
class AppTextField extends StatelessWidget {
  const AppTextField({
    required this.label,
    required this.controller,
    this.error,
    this.enabled = true,
    this.minLines = 1,
    this.maxLines = 1,
    this.textInputAction,
    super.key,
  });

  final String label;
  final TextEditingController controller;
  final String? error;
  final bool enabled;
  final int minLines;
  final int maxLines;
  final TextInputAction? textInputAction;

  @override
  Widget build(BuildContext context) {
    final theme = ShadTheme.of(context);
    final message = error;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        ExcludeSemantics(child: Text(label, style: theme.textTheme.small)),
        const SizedBox(height: Space.xs),
        Semantics(
          label: label,
          textField: true,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: Space.tapTarget),
            child: ShadInput(
              controller: controller,
              enabled: enabled,
              minLines: minLines,
              maxLines: maxLines,
              textInputAction: textInputAction,
            ),
          ),
        ),
        if (message != null) ...[
          const SizedBox(height: Space.xs),
          Semantics(
            liveRegion: true,
            child: Text(
              message,
              style: theme.textTheme.small.copyWith(
                color: theme.colorScheme.destructive,
              ),
            ),
          ),
        ],
      ],
    );
  }
}
