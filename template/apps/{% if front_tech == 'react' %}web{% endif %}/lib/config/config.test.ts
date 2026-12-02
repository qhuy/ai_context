import { allowsAddress, ConfigError, parseAppConfig, readAppConfig } from '.';

describe('app configuration (AUT-8)', () => {
  it('reads the address of the back and drops its trailing slash', () => {
    expect(parseAppConfig({ apiUrl: 'https://api.example.com/' })).toEqual({ apiUrl: 'https://api.example.com' });
  });

  it('reads the value embedded at build time from PUBLIC_BASE_URL', () => {
    vi.stubEnv('APP_API_URL', 'https://api.example.com');
    expect(readAppConfig()).toEqual({ apiUrl: 'https://api.example.com' });
    vi.unstubAllEnvs();
  });

  it.each(['http://localhost:8000', 'http://127.0.0.1:8000', 'http://[::1]:8000'])(
    'accepts plain http towards this machine only: %s',
    (url) => {
      expect(parseAppConfig({ apiUrl: url }).apiUrl).toBe(url);
    },
  );

  it.each(['http://api.example.com', 'http://192.168.1.10:8000', 'http://localhost.example.com'])(
    'refuses plain http towards %s (ASVS V9.1.1)',
    (url) => {
      expect(() => parseAppConfig({ apiUrl: url })).toThrow(ConfigError);
      expect(allowsAddress(url)).toBe(false);
    },
  );

  it.each([undefined, '', 'ftp://x', 'not a url'])('refuses an invalid address and names it: %s', (value) => {
    expect(() => parseAppConfig({ apiUrl: value })).toThrow(/apiUrl/);
  });
});
