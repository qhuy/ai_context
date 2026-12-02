import { execFileSync } from 'node:child_process';

import type { ConfigContext } from 'expo/config';

import appConfig from '../../app.config';

// Build configuration (EXP-2): a store build without the public values of the app
// must fail at build time, not when the user opens it.
const NAMES = ['API_URL', 'PUBLIC_BASE_URL', 'OIDC_ISSUER', 'OIDC_CLIENT_ID', 'EAS_BUILD', 'EAS_BUILD_PROFILE'];
const context = { config: {} } as ConfigContext;

describe('app.config.ts', () => {
  const saved = NAMES.map((name) => [name, process.env[name]] as const);
  beforeEach(() => NAMES.forEach((name) => delete process.env[name]));
  afterAll(() => saved.forEach(([name, value]) => value !== undefined && (process.env[name] = value)));

  it.each(['PUBLIC_BASE_URL', 'OIDC_ISSUER', 'OIDC_CLIENT_ID'])('stops an EAS build without %s', (missing) => {
    Object.assign(process.env, {
      EAS_BUILD: 'true',
      PUBLIC_BASE_URL: 'https://api.example.com',
      OIDC_ISSUER: 'https://idp.example.com',
      OIDC_CLIENT_ID: 'app',
    });
    delete process.env[missing];
    expect(() => appConfig(context)).toThrow(missing);
  });

  it.each(['preview', 'production'])('stops an EAS %s build whose addresses are not https (D1)', (profile) => {
    Object.assign(process.env, {
      EAS_BUILD: 'true',
      EAS_BUILD_PROFILE: profile,
      PUBLIC_BASE_URL: 'http://192.168.1.10:8000',
      OIDC_ISSUER: 'https://idp.example.com',
      OIDC_CLIENT_ID: 'app',
    });
    expect(() => appConfig(context)).toThrow(/PUBLIC_BASE_URL.*https/);
  });

  it('asks for no permission, and has no plugin that would add one (MASVS-PRIVACY-1)', () => {
    const app = appConfig(context);
    expect(app.android?.permissions).toEqual([]);
    const usage = Object.keys(app.ios?.infoPlist ?? {}).filter((key) => key.endsWith('UsageDescription'));
    expect(usage).toEqual([]);
    const plugins = (app.plugins ?? []).map((plugin) => (Array.isArray(plugin) ? plugin[0] : plugin));
    expect(plugins.sort()).toEqual(
      ['expo-localization', 'expo-router', 'expo-secure-store', 'expo-splash-screen', 'expo-web-browser'].sort(),
    );
  });

  // The configuration as the native build gets it, plugins applied (expo config
  // --type introspect): a plugin may add a permission that app.config.ts does not show.
  it('declares no permission once the plugins are applied (MASVS-PRIVACY-1)', () => {
    const output = execFileSync(
      process.execPath,
      [require.resolve('expo/bin/cli'), 'config', '--type', 'introspect', '--json'],
      {
        cwd: `${__dirname}/../..`,
        encoding: 'utf8',
        env: {
          ...process.env,
          EAS_BUILD: 'true',
          EAS_BUILD_PROFILE: 'production',
          PUBLIC_BASE_URL: 'https://api.example.com',
          OIDC_ISSUER: 'https://idp.example.com/realms/app',
          OIDC_CLIENT_ID: 'app',
          NODE_USE_SYSTEM_CA: '0',
        },
      },
    );
    const native = (
      JSON.parse(output) as {
        _internal: {
          modResults: {
            ios: { infoPlist: Record<string, unknown> };
            android: { manifest: { manifest: { 'uses-permission'?: { $: Record<string, string> }[] } } };
          };
        };
      }
    )._internal.modResults;
    // Only the development client's own text, which its build phase deletes from
    // release builds (expo-dev-launcher, withDevLauncher).
    const usage = Object.entries(native.ios.infoPlist).filter(([key]) => key.endsWith('UsageDescription'));
    expect(usage).toEqual([['NSLocalNetworkUsageDescription', expect.stringMatching(/^Expo Dev Launcher /)]]);
    const kept = (native.android.manifest.manifest['uses-permission'] ?? [])
      .map(({ $ }) => $)
      .filter((permission) => permission['tools:node'] !== 'remove')
      .map((permission) => permission['android:name']);
    expect(kept).toEqual(['android.permission.INTERNET']);
  }, 120_000);

  it('passes the three public values to the app', () => {
    Object.assign(process.env, {
      EAS_BUILD: 'true',
      PUBLIC_BASE_URL: 'https://api.example.com',
      OIDC_ISSUER: 'https://idp.example.com',
      OIDC_CLIENT_ID: 'app',
    });
    expect(appConfig(context).extra).toMatchObject({
      apiUrl: 'https://api.example.com',
      oidcIssuer: 'https://idp.example.com',
      oidcClientId: 'app',
    });
  });
});
