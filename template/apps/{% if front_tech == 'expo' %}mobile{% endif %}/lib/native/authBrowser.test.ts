import { createHash } from 'crypto';

import * as WebBrowser from 'expo-web-browser';

import { createSystemAuthBrowser } from './authBrowser';

// The real adapter and the real expo-auth-session; only the native call that opens
// the system browser is replaced. What a device does with it is not proven here.
jest.mock('expo-web-browser', () => ({ maybeCompleteAuthSession: jest.fn(), openAuthSessionAsync: jest.fn() }));
jest.mock('expo-crypto', () => {
  const { createHash: hash, randomBytes } = jest.requireActual('crypto');
  return {
    CryptoDigestAlgorithm: { SHA256: 'sha256' },
    CryptoEncoding: { BASE64: 'base64' },
    getRandomBytes: (n: number) => new Uint8Array(randomBytes(n)),
    getRandomValues: (a: Uint8Array) => a.set(randomBytes(a.length)) ?? a,
    digestStringAsync: async (_: string, text: string) => hash('sha256').update(text).digest('base64'),
  };
});

const open = WebBrowser.openAuthSessionAsync as jest.Mock;
const request = {
  authorizationEndpoint: 'https://idp.test/auth',
  clientId: 'app',
  redirectUri: 'com.example.app://auth/callback',
  scopes: ['openid'],
  nonce: 'nonce-1',
};
const answer = (params: (sent: URLSearchParams) => Record<string, string>) =>
  open.mockImplementation(async (url: string) => ({
    type: 'success',
    url: `${request.redirectUri}?${new URLSearchParams(params(new URL(url).searchParams)).toString()}`,
  }));

describe('system browser adapter (AUT-5)', () => {
  it('asks for a code with PKCE S256, state, nonce and fresh credentials, in an ephemeral session', async () => {
    answer((sent) => ({ code: 'c-1', state: sent.get('state') ?? '' }));
    const result = await createSystemAuthBrowser().authorize(request);
    expect(result).toMatchObject({ type: 'success', code: 'c-1' });
    const [url, returnUrl, options] = open.mock.calls.at(-1) as [string, string, unknown];
    const sent = new URL(url).searchParams;
    const verifier = result.type === 'success' ? result.codeVerifier : '';
    expect(sent.get('code_challenge')).toBe(createHash('sha256').update(verifier).digest('base64url'));
    expect(Object.fromEntries(sent)).toMatchObject({
      response_type: 'code',
      client_id: 'app',
      redirect_uri: request.redirectUri,
      code_challenge_method: 'S256',
      nonce: 'nonce-1',
      prompt: 'login',
    });
    expect((sent.get('state') ?? '').length).toBeGreaterThanOrEqual(10);
    expect(returnUrl).toBe(request.redirectUri);
    expect(options).toMatchObject({ preferEphemeralSession: true });
  });

  it('refuses an answer with another state', async () => {
    answer(() => ({ code: 'stolen', state: 'other' }));
    await expect(createSystemAuthBrowser().authorize(request)).resolves.toMatchObject({ type: 'error' });
  });

  it('reports the refusal of the provider and the closing of the browser', async () => {
    answer((sent) => ({ error: 'access_denied', state: sent.get('state') ?? '' }));
    await expect(createSystemAuthBrowser().authorize(request)).resolves.toEqual({
      type: 'error',
      error: 'access_denied',
    });
    open.mockResolvedValue({ type: 'cancel' });
    await expect(createSystemAuthBrowser().authorize(request)).resolves.toEqual({ type: 'cancel' });
  });
});
