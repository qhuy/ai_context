/// Spacing and size tokens (rule tech-flutter.md): no size nor spacing is
/// written in a widget; colours and text styles come from `ShadTheme.of`
/// (themes of lib/app/theme/).
abstract final class Space {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 16;
  static const double lg = 24;
  static const double xl = 32;

  /// Smallest touch target (rule tech-flutter.md, 48 × 48 points).
  static const double tapTarget = 48;

  /// Widest content column on a tablet.
  static const double contentWidth = 640;
}
