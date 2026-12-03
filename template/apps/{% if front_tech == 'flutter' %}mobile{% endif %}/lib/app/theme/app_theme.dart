import 'package:flutter/widgets.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

/// Light and dark themes of the app (shadcn_ui, slate palette): the only
/// place where colours are chosen. Widgets read them through `ShadTheme.of`.
/// The destructive colour of the palette is changed so that its text, and the
/// text drawn on it, reach the contrast of WCAG AA (4.5:1, UX-2).
abstract final class AppTheme {
  static ShadThemeData get light => ShadThemeData(
    brightness: Brightness.light,
    colorScheme: const ShadSlateColorScheme.light(
      destructive: Color(0xffb91c1c),
      destructiveForeground: Color(0xffffffff),
    ),
  );

  static ShadThemeData get dark => ShadThemeData(
    brightness: Brightness.dark,
    colorScheme: const ShadSlateColorScheme.dark(
      destructive: Color(0xfff87171),
      destructiveForeground: Color(0xff450a0a),
    ),
  );
}
