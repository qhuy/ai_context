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
