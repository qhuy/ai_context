import type { AuthBrowser } from '@/lib/native/authBrowser';
import type { SecureStorage } from '@/lib/storage/secureStore';

// In-memory OpenID Connect provider: discovery, token endpoint (code and refresh,
// with rotation) and revocation, answered through a mocked global fetch.
export interface FakeProvider {
  issuer: string;
  fetch: jest.Mock;
  tokenCalls: URLSearchParams[];
  revoked: string[];
  refreshFails: 'no' | 'invalid_grant' | 'network' | 'server';
  // Awaited before each token answer: lets a test act during a refresh.
  beforeToken: () => Promise<void>;
  rotates: boolean;
  // Announces this address in plain http.
  insecure?: 'authorization' | 'token' | 'revocation';
  revokes: boolean;
  // Awaited before each revocation answer.
  beforeRevocation: () => Promise<void>;
  repeat?: string;
  nonceOverride?: string;
  // Replaces claims of the ID token.
  claims: Record<string, unknown>;
  browser: AuthBrowser & { calls: Parameters<AuthBrowser['authorize']>[0][] };
}

function b64url(value: object): string {
  return btoa(JSON.stringify(value)).replace(/=+$/, '').replace(/\+/g, '-').replace(/\//g, '_');
}

export function createFakeProvider(issuer = 'https://idp.test/realms/app', clientId = 'app'): FakeProvider {
  let generation = 0;
  let lastNonce = '';
  const base = issuer.replace(/\/+$/, '');
  const insecure = (url: string, kind: string) =>
    provider.insecure === kind ? url.replace('https://', 'http://') : url;
  const provider: FakeProvider = {
    issuer,
    tokenCalls: [],
    revoked: [],
    refreshFails: 'no',
    rotates: true,
    revokes: true,
    beforeRevocation: async () => undefined,
    claims: {},
    beforeToken: async () => undefined,
    browser: {
      calls: [],
      async authorize(request) {
        provider.browser.calls.push(request);
        lastNonce = request.nonce;
        return { type: 'success', code: 'code-1', codeVerifier: 'verifier-1' };
      },
    },
    fetch: jest.fn(async (input: RequestInfo | URL, init?: RequestInit) => {
      const url = typeof input === 'string' ? input : input instanceof URL ? input.href : input.url;
      if (url === `${base}/.well-known/openid-configuration`) {
        return new Response(
          JSON.stringify({
            issuer,
            authorization_endpoint: `${insecure(base, 'authorization')}/auth`,
            token_endpoint: `${insecure(base, 'token')}/token`,
            ...(provider.revokes ? { revocation_endpoint: `${insecure(base, 'revocation')}/revoke` } : {}),
          }),
          { headers: { 'Content-Type': 'application/json' } },
        );
      }
      const body = new URLSearchParams(String(init?.body ?? ''));
      if (url === `${base}/token`) {
        provider.tokenCalls.push(body);
        await provider.beforeToken();
        if (body.get('grant_type') === 'refresh_token') {
          if (provider.refreshFails === 'network') throw new TypeError('Network request failed');
          if (provider.refreshFails === 'server') return new Response('<html>oops</html>', { status: 500 });
          if (provider.refreshFails === 'invalid_grant') {
            return new Response(JSON.stringify({ error: 'invalid_grant' }), { status: 400 });
          }
        }
        generation += 1;
        const now = Math.floor(Date.now() / 1000);
        const idToken = `${b64url({ alg: 'none' })}.${b64url({
          iss: issuer,
          aud: clientId,
          exp: now + 300,
          nonce: provider.nonceOverride ?? lastNonce,
          ...provider.claims,
        })}.sig`;
        return new Response(
          JSON.stringify({
            access_token: `access-${generation}`,
            ...(provider.rotates || body.get('grant_type') !== 'refresh_token'
              ? { refresh_token: provider.repeat ?? `refresh-${generation}` }
              : {}),
            token_type: 'Bearer',
            expires_in: 300,
            id_token: idToken,
          }),
          { headers: { 'Content-Type': 'application/json' } },
        );
      }
      if (url === `${base}/revoke`) {
        await provider.beforeRevocation();
        provider.revoked.push(body.get('token') ?? '');
        return new Response(null, { status: 200 });
      }
      throw new Error(`unexpected request ${url}`);
    }),
  };
  return provider;
}

export function createMemoryStorage(): SecureStorage & { data: Map<string, string> } {
  const data = new Map<string, string>();
  return {
    data,
    get: async (key) => data.get(key) ?? null,
    set: async (key, value) => void data.set(key, value),
    remove: async (key) => void data.delete(key),
  };
}
