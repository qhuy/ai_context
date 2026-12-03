import 'package:meta/meta.dart';

/// Build profile (EXP-2): chosen at build time by `--flavor` and
/// `--dart-define-from-file=config/<profile>.json`.
enum BuildProfile { development, preview, production }

/// A configuration value is missing or invalid: the app refuses to start and
/// names the variable, never its value.
final class ConfigError implements Exception {
  const ConfigError(this.variable, this.reason);

  final String variable;
  final String reason;

  @override
  String toString() => 'ConfigError: $variable $reason';
}

/// Public configuration of the app (AUT-8): the address of the API, the issuer
/// of the identity provider and the identifier of the public client. Switching
/// provider changes these values only, never the code. Everything here is
/// embedded in the app, hence public: no secret (SEC-5).
@immutable
final class AppConfig {
  const AppConfig._({
    required this.profile,
    required this.apiBaseUrl,
    required this.oidcIssuer,
    required this.oidcClientId,
    required this.redirectScheme,
  });

  /// Reads and validates the values given at build time (`--dart-define`).
  factory AppConfig.fromEnvironment() => AppConfig.parse(const {
    'APP_PROFILE': String.fromEnvironment('APP_PROFILE'),
    'API_BASE_URL': String.fromEnvironment('API_BASE_URL'),
    'OIDC_ISSUER': String.fromEnvironment('OIDC_ISSUER'),
    'OIDC_CLIENT_ID': String.fromEnvironment('OIDC_CLIENT_ID'),
    'REDIRECT_SCHEME': String.fromEnvironment('REDIRECT_SCHEME'),
  });

  /// Validates every value; throws [ConfigError] on the first invalid one.
  factory AppConfig.parse(Map<String, String> values) {
    String read(String name) {
      final value = (values[name] ?? '').trim();
      if (value.isEmpty) throw ConfigError(name, 'is required');
      return value;
    }

    final profileName = read('APP_PROFILE');
    final profile = BuildProfile.values.where((p) => p.name == profileName);
    if (profile.isEmpty) {
      throw const ConfigError(
        'APP_PROFILE',
        'must be development, preview or production',
      );
    }
    final config = AppConfig._(
      profile: profile.single,
      apiBaseUrl: _absolute('API_BASE_URL', read('API_BASE_URL')),
      oidcIssuer: _absolute('OIDC_ISSUER', read('OIDC_ISSUER')).toString(),
      oidcClientId: read('OIDC_CLIENT_ID'),
      redirectScheme: _scheme(read('REDIRECT_SCHEME')),
    );
    if (!config.allowsAddress(config.apiBaseUrl)) {
      throw const ConfigError('API_BASE_URL', 'must use https');
    }
    if (!config.allowsAddress(Uri.parse(config.oidcIssuer))) {
      throw const ConfigError('OIDC_ISSUER', 'must use https');
    }
    return config;
  }

  final BuildProfile profile;
  final Uri apiBaseUrl;

  /// Issuer exactly as the provider declares it (`iss`), trailing slash included.
  final String oidcIssuer;
  final String oidcClientId;

  /// Scheme of the app, which receives the sign-in redirect.
  final String redirectScheme;

  String get redirectUri => '$redirectScheme://auth/callback';

  /// https everywhere (MASVS-NETWORK-1). Plain http only for the development
  /// profile, and only towards this machine, an emulator or the local network.
  bool allowsAddress(Uri url) {
    if (url.scheme == 'https') return url.host.isNotEmpty;
    if (url.scheme != 'http' || profile != BuildProfile.development) {
      return false;
    }
    return _isLocal(url.host);
  }

  static bool _isLocal(String host) {
    if (host == 'localhost' || host == '127.0.0.1' || host == '::1') {
      return true;
    }
    // Android emulator alias of this machine, and private networks (RFC 1918).
    if (host == '10.0.2.2' || host.endsWith('.local')) return true;
    final parts = host.split('.').map(int.tryParse).toList();
    if (parts.length != 4 || parts.any((p) => p == null || p < 0 || p > 255)) {
      return false;
    }
    final a = parts[0]!;
    final b = parts[1]!;
    return a == 10 ||
        (a == 172 && b >= 16 && b <= 31) ||
        (a == 192 && b == 168);
  }

  static Uri _absolute(String name, String value) {
    final url = Uri.tryParse(value);
    if (url == null ||
        !url.hasScheme ||
        url.host.isEmpty ||
        url.hasQuery ||
        url.hasFragment ||
        url.userInfo.isNotEmpty) {
      throw ConfigError(name, 'must be an absolute address without query');
    }
    return url;
  }

  static String _scheme(String value) {
    if (!RegExp(r'^[a-z][a-z0-9+.-]*$').hasMatch(value) ||
        !value.contains('.')) {
      throw const ConfigError(
        'REDIRECT_SCHEME',
        'must be a reverse domain name in lower case',
      );
    }
    return value;
  }
}
