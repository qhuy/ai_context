import { createHash, randomBytes } from 'crypto';

import { createApiClient, unwrap } from '@/lib/api/client';
import { createSession } from '@/lib/auth/session.native';
import { parseAppConfig } from '@/lib/config';
import type { AuthBrowser } from '@/lib/native/authBrowser';
import { createMemoryStorage } from '@/lib/testing/fakeProvider';

// Native scenario of the pair (CTR-5, AUT-5), run by `make e2e`: the real session
// module of iOS and Android, the generated client, the back on PUBLIC_BASE_URL
// and the development identity provider. The system browser is replaced by
// HTTP requests that fill in the sign-in form of the provider; the secure
// storage by memory (the device keychain needs a simulator).
const env = (name: string, fallback: string) => process.env[name] ?? fallback;
const config = parseAppConfig({
  apiUrl: env('PUBLIC_BASE_URL', 'http://localhost:8000'),
  oidcIssuer: env('OIDC_ISSUER', 'http://localhost:8080/realms/app'),
  oidcClientId: env('OIDC_CLIENT_ID', 'app'),
  redirectScheme: env('E2E_REDIRECT_SCHEME', 'com.example.app'),
});
const USER = { name: env('E2E_USER', 'alice'), password: env('E2E_PASSWORD', 'dev-only-alice') };

// Scripted system browser: follows the provider pages with their cookies, posts
// the credentials and stops at the redirect to the app scheme.
function formBrowser(): AuthBrowser {
  return {
    async authorize(request) {
      const verifier = randomBytes(32).toString('base64url');
      const state = randomBytes(16).toString('base64url');
      const url = new URL(request.authorizationEndpoint);
      url.search = new URLSearchParams({
        response_type: 'code',
        client_id: request.clientId,
        redirect_uri: request.redirectUri,
        scope: request.scopes.join(' '),
        state,
        nonce: request.nonce,
        prompt: 'login',
        code_challenge: createHash('sha256').update(verifier).digest('base64url'),
        code_challenge_method: 'S256',
      }).toString();
      const cookies = new Map<string, string>();
      const keep = (response: Response) => {
        for (const line of response.headers.getSetCookie()) {
          const [pair] = line.split(';');
          const [name, ...value] = (pair ?? '').split('=');
          if (name) cookies.set(name.trim(), value.join('='));
        }
      };
      const header = () => [...cookies].map(([k, v]) => `${k}=${v}`).join('; ');
      const page = await fetch(url, { redirect: 'manual' });
      keep(page);
      const html = await page.text();
      const action = /<form[^>]*id="kc-form-login"[^>]*action="([^"]+)"/.exec(html)?.[1];
      if (!action) throw new Error('sign-in form of the provider not found');
      const posted = await fetch(action.replace(/&amp;/g, '&'), {
        method: 'POST',
        redirect: 'manual',
        headers: { 'Content-Type': 'application/x-www-form-urlencoded', Cookie: header() },
        body: new URLSearchParams({ username: USER.name, password: USER.password, credentialId: '' }).toString(),
      });
      const location = posted.headers.get('Location') ?? '';
      if (!location.startsWith(request.redirectUri)) throw new Error(`unexpected answer ${posted.status} ${location}`);
      const back = new URL(location).searchParams;
      if (back.get('state') !== state) return { type: 'error', error: 'state_mismatch' };
      const code = back.get('code');
      return code
        ? { type: 'success', code, codeVerifier: verifier }
        : { type: 'error', error: back.get('error') ?? 'no_code' };
    },
  };
}

describe('native session against the back and the identity provider', () => {
  it('signs in, creates and lists a note, refreshes, signs out', async () => {
    const storage = createMemoryStorage();
    const session = createSession({ config, browser: formBrowser(), storage });
    await session.restore();
    await expect(session.signIn()).resolves.toBe('signed-in');
    expect(storage.data.size).toBe(1);
    const api = createApiClient({ baseUrl: config.apiUrl, transport: session.transport });

    const me = await unwrap(api.GET('/v1/me'));
    expect(me.issuer).toBe(config.oidcIssuer);
    // example:begin
    const title = `Native ${Date.now()}`;
    const created = await unwrap(api.POST('/v1/notes', { body: { title, body: 'from the native session' } }));
    const page = await unwrap(api.GET('/v1/notes', { params: { query: { limit: 100 } } }));
    expect(page.items.map((n) => n.id)).toContain(created.id);
    // example:end

    // Refresh with rotation: a new refresh token, the old one is refused by the provider.
    const before = JSON.parse(storage.data.values().next().value as string) as { refreshToken: string };
    const sent = await session.transport.authorize(new Request(`${config.apiUrl}/v1/me`));
    await expect(session.transport.renew(sent)).resolves.toBe(true);
    const after = JSON.parse(storage.data.values().next().value as string) as { refreshToken: string };
    expect(after.refreshToken).not.toBe(before.refreshToken);
    await expect(unwrap(api.GET('/v1/me'))).resolves.toMatchObject({ subject: me.subject });

    await session.signOut();
    expect(storage.data.size).toBe(0);
    expect(session.getStatus()).toBe('signed-out');
    const anonymous = await api.GET('/v1/me');
    expect(anonymous.response.status).toBe(401);
    // The revoked refresh token no longer works at the provider.
    const discovery = (await (await fetch(`${config.oidcIssuer}/.well-known/openid-configuration`)).json()) as {
      token_endpoint: string;
    };
    const reuse = await fetch(discovery.token_endpoint, {
      method: 'POST',
      headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
      body: new URLSearchParams({
        grant_type: 'refresh_token',
        refresh_token: after.refreshToken,
        client_id: config.oidcClientId,
      }).toString(),
    });
    expect(reuse.status).toBe(400);
  });
});
