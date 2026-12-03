import 'package:flutter/widgets.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import 'package:app/ui/primitives/tokens.dart';

/// Turning mark of a running action (lucide icon of shadcn_ui). Decorative:
/// the text next to it, or [label], says what runs.
class BusyMark extends StatelessWidget {
  const BusyMark({this.label, this.size = Space.md, super.key});

  final String? label;
  final double size;

  @override
  Widget build(BuildContext context) {
    final mark = Icon(LucideIcons.loaderCircle, size: size)
        .animate(onPlay: (controller) => controller.repeat())
        .rotate(duration: const Duration(seconds: 1));
    final text = label;
    if (text == null) return ExcludeSemantics(child: mark);
    return Semantics(
      liveRegion: true,
      label: text,
      child: ExcludeSemantics(child: mark),
    );
  }
}
