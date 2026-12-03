import 'package:flutter_test/flutter_test.dart';

import 'package:app/core/config/app_config.dart';

Map<String, String> values({
  String profile = 'production',
  String api = 'https://api.example.test',
  String issuer = 'https://id.example.test/realms/app',
  String client = 'app',
  String scheme = 'com.example.app',
}) => {
  'APP_PROFILE': profile,
  'API_BASE_URL': api,
  'OIDC_ISSUER': issuer,
  'OIDC_CLIENT_ID': client,
  'REDIRECT_SCHEME': scheme,
};

void main() {
  test('reads the public values of the app', () {
    final config = AppConfig.parse(values());
    expect(config.profile, BuildProfile.production);
    expect(config.apiBaseUrl, Uri.parse('https://api.example.test'));
    expect(config.oidcIssuer, 'https://id.example.test/realms/app');
    expect(config.redirectUri, 'com.example.app://auth/callback');
  });

  test('switching provider is configuration only (AUT-8): two issuers', () {
    final keycloak = AppConfig.parse(
      values(issuer: 'https://id.example.test/realms/app', client: 'app'),
    );
    final supabase = AppConfig.parse(
      values(
        issuer: 'https://project.supabase.co/auth/v1',
        client: 'mobile-client',
      ),
    );
    expect(keycloak.oidcIssuer, isNot(supabase.oidcIssuer));
    expect(supabase.oidcClientId, 'mobile-client');
  });

  for (final (name, bad) in [
    ('APP_PROFILE', values(profile: 'staging')),
    ('APP_PROFILE', values(profile: '')),
    ('API_BASE_URL', values(api: 'api.example.test')),
    ('API_BASE_URL', values(api: 'https://api.example.test/?a=1')),
    ('API_BASE_URL', values(api: 'https://user:pw@api.example.test')),
    ('OIDC_ISSUER', values(issuer: '')),
    ('OIDC_CLIENT_ID', values(client: ' ')),
    ('REDIRECT_SCHEME', values(scheme: 'App')),
    ('REDIRECT_SCHEME', values(scheme: 'noreverse')),
  ]) {
    test('refuses an invalid $name and names it, never its value', () {
      expect(
        () => AppConfig.parse(bad),
        throwsA(
          isA<ConfigError>()
              .having((e) => e.variable, 'variable', name)
              .having((e) => '$e', 'text', isNot(contains('user:pw'))),
        ),
      );
    });
  }

  test('https only for preview and production (MASVS-NETWORK-1)', () {
    for (final profile in ['preview', 'production']) {
      expect(
        () => AppConfig.parse(
          values(profile: profile, api: 'http://localhost:8000'),
        ),
        throwsA(
          isA<ConfigError>().having((e) => e.variable, 'v', 'API_BASE_URL'),
        ),
      );
      expect(
        () => AppConfig.parse(
          values(profile: profile, issuer: 'http://localhost:8080/realms/app'),
        ),
        throwsA(
          isA<ConfigError>().having((e) => e.variable, 'v', 'OIDC_ISSUER'),
        ),
      );
    }
  });

  test(
    'plain http in development towards this machine and local networks only',
    () {
      final dev = AppConfig.parse(
        values(profile: 'development', api: 'http://localhost:8000'),
      );
      for (final allowed in [
        'http://localhost:8000',
        'http://127.0.0.1:8080',
        'http://10.0.2.2:8000',
        'http://192.168.1.20:8000',
        'http://172.16.0.4',
        'http://mac.local:8000',
        'https://api.example.test',
      ]) {
        expect(dev.allowsAddress(Uri.parse(allowed)), isTrue, reason: allowed);
      }
      for (final refused in [
        'http://api.example.test',
        'http://8.8.8.8',
        'http://172.32.0.1',
        'ftp://localhost',
        'https://',
      ]) {
        expect(dev.allowsAddress(Uri.parse(refused)), isFalse, reason: refused);
      }
    },
  );
}
