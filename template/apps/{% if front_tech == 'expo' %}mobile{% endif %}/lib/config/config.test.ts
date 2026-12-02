import { ConfigError, parseAppConfig } from '.';

const valid = {
  apiUrl: 'https://api.example.com/',
  oidcIssuer: 'https://idp.example.com/realms/app',
  oidcClientId: 'app',
  redirectScheme: 'com.example.app',
};

describe('app configuration (AUT-8)', () => {
  it('reads the public values and drops the trailing slash of the API address', () => {
    expect(parseAppConfig(valid)).toEqual({
      ...valid,
      apiUrl: 'https://api.example.com',
      allowsAddress: expect.any(Function),
    });
  });

  it('keeps the address rule for the addresses the identity provider announces later', () => {
    const outside = parseAppConfig({ ...valid, environment: 'production' }, { development: false });
    expect(outside.allowsAddress('https://idp.example.com/token')).toBe(true);
    expect(outside.allowsAddress('http://idp.example.com/token')).toBe(false);
    expect(outside.allowsAddress('http://localhost:8080/token')).toBe(false);
    const here = parseAppConfig(valid, { development: true });
    expect(here.allowsAddress('http://localhost:8080/token')).toBe(true);
    expect(here.allowsAddress('http://idp.example.com/token')).toBe(false);
  });

  it.each([
    ['apiUrl', 'ftp://x'],
    ['oidcIssuer', ''],
    ['oidcClientId', ''],
    ['redirectScheme', 'Bad Scheme'],
  ])('refuses an invalid %s and names it', (field, value) => {
    expect(() => parseAppConfig({ ...valid, [field]: value })).toThrow(new RegExp(field));
    expect(() => parseAppConfig({ ...valid, [field]: value })).toThrow(ConfigError);
  });

  const http = (host: string, environment?: string) => ({ ...valid, apiUrl: `http://${host}:8000`, environment });

  it.each(['api.example.com', '8.8.8.8', 'localhost.example.com'])(
    'refuses plain http towards %s, even in development',
    (host) => {
      expect(() => parseAppConfig(http(host), { development: true })).toThrow(/apiUrl/);
      expect(() => parseAppConfig({ ...valid, oidcIssuer: `http://${host}` }, { development: true })).toThrow(
        /oidcIssuer/,
      );
    },
  );

  it.each(['localhost', '10.0.2.2', '192.168.1.20'])('accepts plain http towards %s in development', (host) => {
    expect(parseAppConfig(http(host), { development: true }).apiUrl).toBe(`http://${host}:8000`);
  });

  it.each(['10.0.2.2', '192.168.1.20', '172.16.0.1'])(
    'refuses plain http towards %s outside development (D1)',
    (host) => {
      expect(() => parseAppConfig(http(host), { development: false })).toThrow(/apiUrl/);
    },
  );

  it.each(['preview', 'production'])('refuses plain http in a %s build, this machine included (D1)', (environment) => {
    expect(() => parseAppConfig(http('localhost', environment), { development: false })).toThrow(/apiUrl/);
  });

  it('accepts plain http towards this machine only in a local build (web scenario)', () => {
    expect(parseAppConfig(http('localhost'), { development: false }).apiUrl).toBe('http://localhost:8000');
  });

  it('refuses a missing configuration', () => {
    expect(() => parseAppConfig(undefined)).toThrow(ConfigError);
  });
});
