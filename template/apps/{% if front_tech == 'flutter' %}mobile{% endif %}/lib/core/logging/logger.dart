import 'dart:developer' as developer;

/// Where a log line goes.
typedef LogSink = void Function(String line);

/// The only way the app writes a log (rule tech-flutter.md: `print` is
/// forbidden). A line names an event and stable codes, never a token nor a
/// personal datum (PRV-1); values that look like a token or an e-mail address
/// are replaced before anything is written.
final class AppLogger {
  const AppLogger([this._sink = _developer]);

  final LogSink _sink;

  /// Writes an event; [code] and [requestId] are stable, safe to log.
  void event(String name, {String? code, String? requestId}) {
    final parts = <String>[
      name,
      if (code != null) 'code=$code',
      if (requestId != null) 'request=$requestId',
    ];
    _sink(redact(parts.join(' ')));
  }

  static void _developer(String line) => developer.log(line, name: 'app');

  static final RegExp _jwt = RegExp(
    r'[A-Za-z0-9_-]{8,}\.[A-Za-z0-9_-]{8,}\.[A-Za-z0-9_-]*',
  );
  static final RegExp _bearer = RegExp(r'Bearer\s+\S+', caseSensitive: false);
  static final RegExp _email = RegExp(r'[^\s@]+@[^\s@]+\.[^\s@]+');

  /// Removes what could be a token or an e-mail address.
  static String redact(String message) => message
      .replaceAll(_bearer, 'Bearer [redacted]')
      .replaceAll(_jwt, '[redacted]')
      .replaceAll(_email, '[redacted]');
}
