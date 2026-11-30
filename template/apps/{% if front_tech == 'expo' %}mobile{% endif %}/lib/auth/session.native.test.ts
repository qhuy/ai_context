import { createApiClient, unwrap } from '@/lib/api/client';
import { parseAppConfig, type AppConfig } from '@/lib/config';
import { createFakeProvider, createMemoryStorage, type FakeProvider } from '@/lib/testing/fakeProvider';

import { createSession, redirectUri, STORAGE_KEY } from './session.native';

const API = 'https://api.test';

function setup(issuer?: string) {
  const provider = createFakeProvider(issuer);
  global.fetch = provider.fetch as unknown as typeof fetch;
  const config: AppConfig = parseAppConfig({
    apiUrl: API,
    oidcIssuer: provider.issuer,
    oidcClientId: 'app',
    redirectScheme: 'com.example.app',
  });
  const storage = createMemoryStorage();
  const session = createSession({ config, browser: provider.browser, storage, nonce: () => 'nonce-1' });
  return { provider, storage, session, config };
}

// Back that accepts only the given access token.
function backAccepting(provider: FakeProvider, valid: () => string) {
  const seen: (string | null)[] = [];
  const send = jest.fn(async (request: Request) => {
    const auth = request.headers.get('Authorization');
    seen.push(auth);
    if (auth !== `Bearer ${valid()}`) return new Response(JSON.stringify({ code: 'unauthenticated' }), { status: 401 });
    return new Response(JSON.stringify({ ok: true }), { headers: { 'Content-Type': 'application/json' } });
  });
  return { send, seen, provider };
}

describe('native session (AUT-5)', () => {
  it('starts signed out with an empty secure storage', async () => {
    const { session } = setup();
    await session.restore();
    expect(session.getStatus()).toBe('signed-out');
  });

  it('signs in with Authorization Code + PKCE and keeps the tokens in the secure storage only', async () => {
    const { session, storage, provider, config } = setup();
    await session.restore();
    await expect(session.signIn()).resolves.toBe('signed-in');
    const [request] = provider.browser.calls;
    expect(request).toEqual({
      authorizationEndpoint: `${provider.issuer}/auth`,
      clientId: 'app',
      redirectUri: redirectUri(config),
      scopes: ['openid'],
      nonce: 'nonce-1',
    });
    const exchange = provider.tokenCalls[0];
    expect(exchange?.get('grant_type')).toBe('authorization_code');
    expect(exchange?.get('code_verifier')).toBe('verifier-1');
    expect(exchange?.get('redirect_uri')).toBe('com.example.app://auth/callback');
    expect(JSON.parse(storage.data.get(STORAGE_KEY) ?? '{}')).toMatchObject({
      accessToken: 'access-1',
      refreshToken: 'refresh-1',
    });
    expect(session.getStatus()).toBe('signed-in');
  });

  it('refuses an ID token whose nonce differs and stores nothing', async () => {
    const { session, storage, provider } = setup();
    provider.nonceOverride = 'other';
    await expect(session.signIn()).rejects.toMatchObject({ reason: 'id_token_nonce' });
    expect(storage.data.size).toBe(0);
  });

  it.each([
    ['id_token_issuer', { iss: 'https://other.test' }],
    ['id_token_audience', { aud: 'another-client' }],
    ['id_token_audience', { aud: ['a', 'b'] }],
    ['id_token_expired', { exp: 1 }],
    ['id_token_expired', { exp: 'never' }],
  ])('refuses an ID token (%s, %j) and stores nothing', async (reason, claims) => {
    const { session, storage, provider } = setup();
    provider.claims = claims;
    await expect(session.signIn()).rejects.toMatchObject({ reason });
    expect(storage.data.size).toBe(0);
    expect(session.getStatus()).not.toBe('signed-in');
  });

  it('refuses a discovery document of another issuer', async () => {
    const { session, provider } = setup();
    provider.fetch.mockImplementationOnce(
      async () =>
        new Response(JSON.stringify({ issuer: 'https://evil.test', authorization_endpoint: 'x', token_endpoint: 'y' })),
    );
    await expect(session.signIn()).rejects.toMatchObject({ reason: 'issuer_mismatch' });
  });

  it('returns cancelled when the user closes the browser', async () => {
    const { session, provider } = setup();
    provider.browser.authorize = async () => ({ type: 'cancel' });
    await expect(session.signIn()).resolves.toBe('cancelled');
    expect(session.getStatus()).not.toBe('signed-in');
  });

  it('reports an authorization error', async () => {
    const { session, provider } = setup();
    provider.browser.authorize = async () => ({ type: 'error', error: 'access_denied' });
    await expect(session.signIn()).rejects.toMatchObject({ reason: 'access_denied' });
  });

  it('sends the bearer token and refreshes once for concurrent 401s, then replays', async () => {
    const { session, provider } = setup();
    await session.signIn();
    let current = 'access-1';
    const back = backAccepting(provider, () => current);
    const api = createApiClient({ baseUrl: API, transport: session.transport, fetch: back.send });
    current = 'access-2'; // the back now refuses access-1
    const results = await Promise.all([api.GET('/v1/me'), api.GET('/v1/me'), api.GET('/v1/me')]);
    expect(results.map((r) => r.response.status)).toEqual([200, 200, 200]);
    expect(provider.tokenCalls.filter((c) => c.get('grant_type') === 'refresh_token')).toHaveLength(1);
    expect(provider.tokenCalls[1]?.get('refresh_token')).toBe('refresh-1');
    expect(back.seen.filter((h) => h === 'Bearer access-2')).toHaveLength(3);
  });

  it('purges the session and signs out when the refresh is refused', async () => {
    const { session, provider, storage } = setup();
    await session.signIn();
    provider.refreshFails = 'invalid_grant';
    const back = backAccepting(provider, () => 'never');
    const api = createApiClient({ baseUrl: API, transport: session.transport, fetch: back.send });
    const statuses: string[] = [];
    session.subscribe((s) => statuses.push(s));
    const result = await api.GET('/v1/me');
    expect(result.response.status).toBe(401);
    expect(storage.data.has(STORAGE_KEY)).toBe(false);
    expect(statuses).toEqual(['signed-out']);
    expect(back.send).toHaveBeenCalledTimes(1);
  });

  it('keeps the session when the provider cannot be reached', async () => {
    const { session, provider, storage } = setup();
    await session.signIn();
    provider.refreshFails = 'network';
    await expect(
      session.transport.renew(new Request(`${API}/v1/me`, { headers: { Authorization: 'Bearer access-1' } })),
    ).resolves.toBe(false);
    expect(storage.data.has(STORAGE_KEY)).toBe(true);
    expect(session.getStatus()).toBe('signed-in');
  });

  it('refreshes before sending a token that is about to expire', async () => {
    const { session, provider, storage } = setup();
    let clock = Date.now();
    const config = parseAppConfig({
      apiUrl: API,
      oidcIssuer: provider.issuer,
      oidcClientId: 'app',
      redirectScheme: 'com.example.app',
    });
    const timed = createSession({ config, browser: provider.browser, storage, nonce: () => 'n', now: () => clock });
    void session;
    await timed.signIn();
    clock += 290_000;
    const request = await timed.transport.authorize(new Request(`${API}/v1/me`));
    expect(request.headers.get('Authorization')).toBe('Bearer access-2');
  });

  it('keeps the session when the provider answers a server error', async () => {
    const { session, provider, storage } = setup();
    await session.signIn();
    provider.refreshFails = 'server';
    const back = backAccepting(provider, () => 'never');
    const api = createApiClient({ baseUrl: API, transport: session.transport, fetch: back.send });
    expect((await api.GET('/v1/me')).response.status).toBe(401);
    expect(storage.data.has(STORAGE_KEY)).toBe(true);
    expect(session.getStatus()).toBe('signed-in');
  });

  it('does not refresh again for a 401 received after another request already refreshed', async () => {
    const { session, provider } = setup();
    await session.signIn();
    let release: () => void = () => undefined;
    const late = new Promise<void>((resolve) => (release = resolve));
    const send = jest.fn(async (request: Request) => {
      const fresh = request.headers.get('Authorization') === 'Bearer access-2';
      if (!fresh && request.url.endsWith('/v1/notes-late')) await late;
      return new Response(JSON.stringify({}), {
        status: fresh ? 200 : 401,
        headers: { 'Content-Type': 'application/json' },
      });
    });
    const api = createApiClient({ baseUrl: API, transport: session.transport, fetch: send });
    const slow = api.GET('/v1/notes-late' as '/v1/me');
    expect((await api.GET('/v1/me')).response.status).toBe(200);
    release();
    expect((await slow).response.status).toBe(200);
    expect(provider.tokenCalls.filter((c) => c.get('grant_type') === 'refresh_token')).toHaveLength(1);
  });

  it('never brings the tokens back when a refresh ends after the sign-out, and revokes the last one', async () => {
    const { session, provider, storage } = setup();
    await session.signIn();
    let release: () => void = () => undefined;
    const gate = new Promise<void>((resolve) => (release = resolve));
    provider.beforeToken = () => gate;
    const request = await session.transport.authorize(new Request(`${API}/v1/me`));
    const renewal = session.transport.renew(request);
    const out = session.signOut();
    release();
    await Promise.all([renewal, out]);
    expect(storage.data.size).toBe(0);
    expect(session.getStatus()).toBe('signed-out');
    expect(provider.revoked).toEqual(['refresh-1', 'refresh-2']);
  });

  it('starts no refresh once the sign-out has begun (B1)', async () => {
    const { session, provider, storage } = setup();
    await session.signIn();
    const sent = await session.transport.authorize(new Request(`${API}/v1/me`));
    let release: () => void = () => undefined;
    const revocation = new Promise<void>((resolve) => (release = resolve));
    provider.beforeRevocation = () => revocation;
    const out = session.signOut();
    const renewal = session.transport.renew(sent);
    release();
    await Promise.all([out, renewal]);
    await expect(renewal).resolves.toBe(false);
    expect(provider.tokenCalls.filter((c) => c.get('grant_type') === 'refresh_token')).toHaveLength(0);
    expect(storage.data.size).toBe(0);
    const after = await session.transport.authorize(new Request(`${API}/v1/me`));
    expect(after.headers.get('Authorization')).toBeNull();
  });

  it.each(['sign-out', 'refused refresh'])(
    'signs out even if the keychain cannot be erased: %s (E2)',
    async (cause) => {
      const { session, provider, storage, config } = setup();
      await session.signIn();
      const seen: string[] = [];
      session.subscribe((s) => seen.push(s));
      const erase = storage.remove;
      storage.remove = async () => {
        throw new Error('keychain failure');
      };
      if (cause === 'sign-out') await session.signOut();
      else {
        provider.refreshFails = 'invalid_grant';
        const sent = await session.transport.authorize(new Request(`${API}/v1/me`));
        await expect(session.transport.renew(sent)).resolves.toBe(false);
      }
      expect(session.getStatus()).toBe('signed-out');
      expect(seen).toEqual(['signed-out']);
      const request = await session.transport.authorize(new Request(`${API}/v1/me`));
      expect(request.headers.get('Authorization')).toBeNull();
      // Told, resumable, and nothing usable is left behind.
      expect(session.purgePending()).toBe(true);
      await expect(session.retryPurge()).resolves.toBe(false);
      const restarted = createSession({ config, browser: provider.browser, storage });
      await restarted.restore();
      expect(restarted.getStatus()).toBe('signed-out');
      storage.remove = erase;
      await expect(session.retryPurge()).resolves.toBe(true);
      expect(session.purgePending()).toBe(false);
      expect(storage.data.size).toBe(0);
    },
  );

  // Lets the pending promises run, then the given time pass.
  const pass = (ms: number) => jest.advanceTimersByTimeAsync(ms);
  const never = () => new Promise<never>(() => undefined);

  describe('nothing waits for ever (H1)', () => {
    beforeEach(() => jest.useFakeTimers({ now: Date.now() }));
    afterEach(() => jest.useRealTimers());

    it.each(['revocation', 'refresh'])('signs out and erases at once while the %s does not answer', async (call) => {
      const { session, provider, storage } = setup();
      await session.signIn();
      let release: () => void = () => undefined;
      const gate = new Promise<void>((resolve) => (release = resolve));
      if (call === 'revocation') provider.beforeRevocation = () => gate;
      else {
        provider.beforeToken = () => gate;
        void session.transport.renew(await session.transport.authorize(new Request(`${API}/v1/me`)));
      }
      let ended = false;
      void session.signOut().then(() => (ended = true));
      await pass(0);
      expect(session.getStatus()).toBe('signed-out');
      expect(storage.data.size).toBe(0);
      await pass(20_000);
      expect(ended).toBe(true);
      // The late answer changes nothing, and what it brings is revoked.
      release();
      await pass(0);
      expect(storage.data.size).toBe(0);
      expect(session.getStatus()).toBe('signed-out');
      if (call === 'refresh') expect(provider.revoked).toContain('refresh-2');
    });

    it('gives up a refresh that does not answer, and keeps what it brings later', async () => {
      const { session, provider, storage } = setup();
      await session.signIn();
      let release: () => void = () => undefined;
      provider.beforeToken = () => new Promise<void>((resolve) => (release = resolve));
      const renewal = session.transport.renew(await session.transport.authorize(new Request(`${API}/v1/me`)));
      await pass(20_000);
      await expect(renewal).resolves.toBe(false);
      expect(session.getStatus()).toBe('signed-in');
      release();
      await pass(0);
      expect(storage.data.get(STORAGE_KEY)).toContain('refresh-2');
    });

    it('starts signed out when the keychain does not answer, whatever it answers later', async () => {
      const { config, provider, storage } = setup();
      let answer: (value: string | null) => void = () => undefined;
      storage.get = () => new Promise((resolve) => (answer = resolve));
      const session = createSession({ config, browser: provider.browser, storage });
      const restored = session.restore();
      await pass(20_000);
      await restored;
      expect(session.getStatus()).toBe('signed-out');
      answer(JSON.stringify({ accessToken: 'a', refreshToken: 'r', expiresAt: Date.now() + 1e6 }));
      await pass(0);
      expect(session.getStatus()).toBe('signed-out');
      const request = await session.transport.authorize(new Request(`${API}/v1/me`));
      expect(request.headers.get('Authorization')).toBeNull();
    });

    it('fails the sign-in when the provider does not answer', async () => {
      const { session, provider } = setup();
      provider.fetch.mockImplementation(never);
      const signIn = session.signIn().catch((error: unknown) => error);
      await pass(40_000);
      await expect(signIn).resolves.toMatchObject({ reason: 'timeout' });
    });

    it('fails a request that does not answer', async () => {
      const { session } = setup();
      await session.signIn();
      const api = createApiClient({ baseUrl: API, transport: session.transport, fetch: never });
      const call = unwrap(api.GET('/v1/me')).catch((error: unknown) => error);
      await pass(40_000);
      await expect(call).resolves.toMatchObject({ code: 'network_error' });
    });

    it.each(['queued', 'running'])(
      'leaves nothing of a sign-in refused by a slow keychain (%s write)',
      async (kind) => {
        const { session, provider, storage } = setup();
        let release: () => void = () => undefined;
        const gate = new Promise<void>((resolve) => (release = resolve));
        const { set, remove } = storage;
        if (kind === 'queued') {
          await session.signIn();
          storage.remove = async (key) => {
            await gate;
            await remove(key);
          };
          void session.signOut();
        } else {
          storage.set = async (key, value) => {
            await gate;
            await set(key, value);
          };
        }
        const refused = session.signIn().catch((error: unknown) => error);
        await pass(20_000);
        await expect(refused).resolves.toMatchObject({ reason: 'storage' });
        const written = jest.spyOn(storage.data, 'set');
        release();
        await pass(20_000);
        // A write still queued is dropped, not written then removed.
        if (kind === 'queued') expect(written).not.toHaveBeenCalled();
        expect(storage.data.size).toBe(0);
        expect(provider.revoked.at(-1)).toMatch(/^refresh-/);
        expect(session.getStatus()).not.toBe('signed-in');
      },
    );

    it('revokes the tokens of a sign-in that the provider answers too late', async () => {
      const { session, provider, storage } = setup();
      let release: () => void = () => undefined;
      provider.beforeToken = () => new Promise<void>((resolve) => (release = resolve));
      const refused = session.signIn().catch((error: unknown) => error);
      await pass(40_000);
      await expect(refused).resolves.toMatchObject({ reason: 'timeout' });
      release();
      await pass(0);
      expect(provider.revoked).toEqual(['refresh-1']);
      expect(storage.data.size).toBe(0);
    });

    it('refuses a new sign-in while the keychain still owes the erasure of the previous session (G2)', async () => {
      const { session, storage } = setup();
      await session.signIn();
      storage.remove = never;
      void session.signOut();
      const again = session.signIn().catch((error: unknown) => error);
      await pass(20_000);
      await expect(again).resolves.toMatchObject({ reason: 'storage' });
      expect(session.getStatus()).toBe('signed-out');
    });
  });

  it('never erases the tokens of a new sign-in with the end of the previous session (G2)', async () => {
    const { session, provider, storage, config } = setup();
    await session.signIn();
    const remove = storage.remove;
    let release: () => void = () => undefined;
    const gate = new Promise<void>((resolve) => (release = resolve));
    storage.remove = async (key) => {
      await gate;
      await remove(key);
    };
    const out = session.signOut();
    const again = session.signIn();
    release();
    await Promise.all([out, again]);
    expect(session.getStatus()).toBe('signed-in');
    const restarted = createSession({ config, browser: provider.browser, storage });
    await restarted.restore();
    expect(restarted.getStatus()).toBe('signed-in');
    await session.retryPurge();
    expect(storage.data.size).toBe(1);
  });

  // A refresh of the first session still under way while the second one is open.
  async function twoSessions() {
    const parts = setup();
    const { session, provider } = parts;
    await session.signIn();
    let release: () => void = () => undefined;
    const gate = new Promise<void>((resolve) => (release = resolve));
    provider.beforeToken = () => gate;
    void session.transport.renew(await session.transport.authorize(new Request(`${API}/v1/me`)));
    await session.signOut();
    provider.beforeToken = async () => undefined;
    await session.signIn();
    const settle = () => new Promise((resolve) => setTimeout(resolve, 5));
    return { ...parts, release, settle };
  }

  it('does not end a session because the refresh of the previous one is refused late', async () => {
    const { session, provider, storage, release, settle } = await twoSessions();
    provider.refreshFails = 'invalid_grant';
    release();
    await settle();
    expect(session.getStatus()).toBe('signed-in');
    expect(storage.data.size).toBe(1);
  });

  it('keeps one shared refresh when the one of the previous session ends late', async () => {
    const { session, provider, release, settle } = await twoSessions();
    let releaseSecond: () => void = () => undefined;
    const second = new Promise<void>((resolve) => (releaseSecond = resolve));
    provider.beforeToken = () => second;
    const before = provider.tokenCalls.length;
    const sent = await session.transport.authorize(new Request(`${API}/v1/me`));
    const first = session.transport.renew(sent);
    release();
    await settle();
    const other = session.transport.renew(sent);
    releaseSecond();
    await expect(Promise.all([first, other])).resolves.toEqual([true, true]);
    expect(provider.tokenCalls).toHaveLength(before + 1);
  });

  it('lets the requests of the next user through after an account deletion', async () => {
    const { session } = setup();
    await session.signIn();
    await session.transport.hold();
    await session.signOut();
    await session.signIn();
    const request = await session.transport.authorize(new Request(`${API}/v1/me`));
    expect(request.headers.get('Authorization')).toBe('Bearer access-2');
  });

  it('does not replay under the user who signs in a request sent before anyone was signed in', async () => {
    const { session } = setup();
    await session.restore();
    let release: () => void = () => undefined;
    const gate = new Promise<void>((resolve) => (release = resolve));
    const send = jest.fn(async () => {
      await gate;
      return new Response('{}', { status: 401, headers: { 'Content-Type': 'application/json' } });
    });
    const api = createApiClient({ baseUrl: API, transport: session.transport, fetch: send });
    const call = unwrap(api.GET('/v1/me')).catch((error: unknown) => error);
    await new Promise((resolve) => setTimeout(resolve, 0));
    await session.signIn();
    release();
    await expect(call).resolves.toMatchObject({ code: 'unauthenticated' });
    expect(send).toHaveBeenCalledTimes(1);
  });

  it('forgets a failed erasure once a new session is stored', async () => {
    const { session, storage } = setup();
    await session.signIn();
    storage.remove = async () => {
      throw new Error('keychain failure');
    };
    await session.signOut();
    expect(session.purgePending()).toBe(true);
    await session.signIn();
    expect(session.purgePending()).toBe(false);
  });

  it('never shares the refresh of a session with the next one', async () => {
    const { session, provider } = setup();
    await session.signIn();
    let release: () => void = () => undefined;
    const gate = new Promise<void>((resolve) => (release = resolve));
    provider.beforeToken = () => gate;
    void session.transport.renew(await session.transport.authorize(new Request(`${API}/v1/me`)));
    await session.signOut();
    provider.beforeToken = async () => undefined;
    await session.signIn();
    const sent = await session.transport.authorize(new Request(`${API}/v1/me`));
    await expect(session.transport.renew(sent)).resolves.toBe(true);
    release();
    await new Promise((resolve) => setTimeout(resolve, 5));
    const after = await session.transport.authorize(new Request(`${API}/v1/me`));
    expect(after.headers.get('Authorization')).not.toBe(sent.headers.get('Authorization'));
    expect(session.getStatus()).toBe('signed-in');
  });

  it('signs out at once even if the keychain never answers', async () => {
    const { session, storage } = setup();
    await session.signIn();
    storage.remove = () => new Promise(() => undefined);
    void session.signOut();
    await new Promise((resolve) => setTimeout(resolve, 10));
    expect(session.getStatus()).toBe('signed-out');
  });

  it('tells of an erasure only once it has failed, and as soon as it has', async () => {
    const { session, storage, config, provider } = setup();
    const told: boolean[] = [];
    session.subscribePurge(() => told.push(session.purgePending()));
    await session.restore(); // nothing stored: nothing to erase
    await session.signIn();
    await session.signOut();
    expect(told).toEqual([]);
    await session.signIn();
    const remove = storage.remove;
    storage.remove = async () => {
      throw new Error('keychain failure');
    };
    await session.signOut();
    expect(told).toEqual([true]);
    storage.remove = remove;
    await session.retryPurge();
    expect(told).toEqual([true, false]);
    // A cold start with an empty keychain touches nothing.
    const calls: string[] = [];
    storage.remove = async () => void calls.push('remove');
    const cold = createSession({ config, browser: provider.browser, storage });
    await cold.restore();
    expect(calls).toEqual([]);
  });

  it('does not sign in when the keychain refuses the tokens, and revokes them', async () => {
    const { session, provider, storage } = setup();
    storage.set = async () => {
      throw new Error('keychain full');
    };
    await expect(session.signIn()).rejects.toMatchObject({ reason: 'storage' });
    expect(provider.revoked).toEqual(['refresh-1']);
    expect(session.getStatus()).not.toBe('signed-in');
    const request = await session.transport.authorize(new Request(`${API}/v1/me`));
    expect(request.headers.get('Authorization')).toBeNull();
  });

  it('keeps the renewed tokens in memory when the keychain refuses them', async () => {
    const { session, storage } = setup();
    await session.signIn();
    storage.set = async () => {
      throw new Error('keychain full');
    };
    const sent = await session.transport.authorize(new Request(`${API}/v1/me`));
    await expect(session.transport.renew(sent)).resolves.toBe(true);
    const request = await session.transport.authorize(new Request(`${API}/v1/me`));
    expect(request.headers.get('Authorization')).toBe('Bearer access-2');
    expect(storage.data.size).toBe(0);
  });

  it('gives no token to a request, and no replay, while the sign-out is under way', async () => {
    const { session, provider } = setup();
    await session.signIn();
    let release: () => void = () => undefined;
    const revocation = new Promise<void>((resolve) => (release = resolve));
    provider.beforeRevocation = () => revocation;
    const out = session.signOut();
    const request = await session.transport.authorize(new Request(`${API}/v1/me`));
    expect(request.headers.get('Authorization')).toBeNull();
    const older = new Request(`${API}/v1/me`, { headers: { Authorization: 'Bearer access-0' } });
    await expect(session.transport.renew(older)).resolves.toBe(false);
    release();
    await out;
  });

  it('does not deliver the answer of a replay once the session has ended', async () => {
    const { session } = setup();
    await session.signIn();
    let release: () => void = () => undefined;
    const gate = new Promise<void>((resolve) => (release = resolve));
    let calls = 0;
    const send = jest.fn(async () => {
      calls += 1;
      if (calls === 1) return new Response('{}', { status: 401, headers: { 'Content-Type': 'application/json' } });
      await gate;
      return new Response('{}', { status: 200, headers: { 'Content-Type': 'application/json' } });
    });
    const api = createApiClient({ baseUrl: API, transport: session.transport, fetch: send });
    const pending = unwrap(api.GET('/v1/me')).catch((error: unknown) => error);
    while (calls < 2) await new Promise((resolve) => setTimeout(resolve, 0));
    await session.signOut();
    release();
    await expect(pending).resolves.toMatchObject({ code: 'unauthenticated' });
  });

  it.each(['authorization', 'token', 'revocation'])(
    'refuses, outside development, a provider whose %s address is plain http (L1)',
    async (kind) => {
      const { provider, storage } = setup();
      const strict = parseAppConfig(
        {
          apiUrl: API,
          oidcIssuer: provider.issuer,
          oidcClientId: 'app',
          redirectScheme: 'com.example.app',
          environment: 'production',
        },
        { development: false },
      );
      provider.insecure = kind as 'authorization' | 'token' | 'revocation';
      const session = createSession({ config: strict, browser: provider.browser, storage, nonce: () => 'n' });
      await expect(session.signIn()).rejects.toMatchObject({ reason: 'insecure_endpoint' });
      expect(provider.browser.calls).toHaveLength(0);
      expect(provider.tokenCalls).toHaveLength(0);
    },
  );

  it('accepts a provider on this machine in development', async () => {
    const provider = createFakeProvider('http://localhost:8080/realms/app');
    global.fetch = provider.fetch as unknown as typeof fetch;
    const local = parseAppConfig(
      {
        apiUrl: 'http://localhost:8000',
        oidcIssuer: provider.issuer,
        oidcClientId: 'app',
        redirectScheme: 'com.example.app',
      },
      { development: true },
    );
    const session = createSession({
      config: local,
      browser: provider.browser,
      storage: createMemoryStorage(),
      nonce: () => 'n',
    });
    await expect(session.signIn()).resolves.toBe('signed-in');
  });

  it('refuses a provider that cannot revoke, before opening the browser (D2)', async () => {
    const { session, provider, storage } = setup();
    provider.revokes = false;
    await expect(session.signIn()).rejects.toMatchObject({ reason: 'revocation_unsupported' });
    expect(provider.browser.calls).toHaveLength(0);
    expect(storage.data.size).toBe(0);
  });

  it.each([401, 200])('gives nothing of a request to the next user: late %i (B2)', async (late) => {
    const { session } = setup();
    await session.signIn();
    let release: () => void = () => undefined;
    const gate = new Promise<void>((resolve) => (release = resolve));
    const sent: (string | null)[] = [];
    const send = jest.fn(async (request: Request) => {
      sent.push(request.headers.get('Authorization'));
      await gate;
      return new Response(JSON.stringify({ title: 'private note of Alice' }), {
        status: late,
        headers: { 'Content-Type': 'application/json' },
      });
    });
    const api = createApiClient({ baseUrl: API, transport: session.transport, fetch: send });
    const ofAlice = unwrap(api.DELETE('/v1/me')).then(
      () => 'delivered',
      (error: unknown) => error,
    );
    await new Promise((resolve) => setTimeout(resolve, 0));
    await session.signOut();
    await session.signIn();
    release();
    await expect(ofAlice).resolves.toMatchObject({ code: 'unauthenticated' });
    expect(sent).toEqual(['Bearer access-1']);
  });

  it('delivers nothing of a body that arrives after the session (I2)', async () => {
    const { session } = setup();
    await session.signIn();
    let send: (chunk: Uint8Array) => void = () => undefined;
    const body = new ReadableStream<Uint8Array>({
      start(controller) {
        send = (chunk) => {
          controller.enqueue(chunk);
          controller.close();
        };
      },
    });
    const api = createApiClient({
      baseUrl: API,
      transport: session.transport,
      fetch: async () => new Response(body, { status: 200, headers: { 'Content-Type': 'application/json' } }),
    });
    const call = unwrap(api.GET('/v1/me')).catch((error: unknown) => error);
    await new Promise((resolve) => setTimeout(resolve, 5));
    await session.signOut();
    await session.signIn();
    send(new TextEncoder().encode('{"subject":"private datum of Alice"}'));
    await expect(call).resolves.toMatchObject({ code: 'unauthenticated' });
  });

  it('sends nothing for a request whose session ends while its token is refreshed (B2)', async () => {
    const first = setup();
    let clock = Date.now();
    const session = createSession({
      config: first.config,
      browser: first.provider.browser,
      storage: first.storage,
      nonce: () => 'n',
      now: () => clock,
    });
    await session.signIn();
    clock += 290_000;
    let release: () => void = () => undefined;
    const gate = new Promise<void>((resolve) => (release = resolve));
    first.provider.beforeToken = () => gate;
    const send = jest.fn(async () => new Response('{}', { status: 200 }));
    const api = createApiClient({ baseUrl: API, transport: session.transport, fetch: send });
    const pending = unwrap(api.GET('/v1/me')).catch((error: unknown) => error);
    await new Promise((resolve) => setTimeout(resolve, 0));
    const out = session.signOut();
    release();
    await out;
    await expect(pending).resolves.toMatchObject({ code: 'unauthenticated' });
    expect(send).not.toHaveBeenCalled();
  });

  it('starts signed out when the secure storage cannot be read', async () => {
    const { config, provider, storage } = setup();
    storage.get = async () => {
      throw new Error('keychain locked');
    };
    const session = createSession({ config, browser: provider.browser, storage });
    await session.restore();
    expect(session.getStatus()).toBe('signed-out');
  });

  it.each(['missing', 'same'])('purges when the provider does not rotate the refresh token (%s)', async (kind) => {
    const { session, provider, storage } = setup();
    await session.signIn();
    if (kind === 'missing') provider.rotates = false;
    else provider.repeat = 'refresh-1';
    const sent = await session.transport.authorize(new Request(`${API}/v1/me`));
    await expect(session.transport.renew(sent)).resolves.toBe(false);
    expect(storage.data.size).toBe(0);
    expect(session.getStatus()).toBe('signed-out');
  });

  it('restores the stored tokens and drops an unreadable value', async () => {
    const first = setup();
    await first.session.signIn();
    const again = createSession({ config: first.config, browser: first.provider.browser, storage: first.storage });
    await again.restore();
    expect(again.getStatus()).toBe('signed-in');
    first.storage.data.set(STORAGE_KEY, '{not json');
    const broken = createSession({ config: first.config, browser: first.provider.browser, storage: first.storage });
    await broken.restore();
    expect(broken.getStatus()).toBe('signed-out');
    expect(first.storage.data.has(STORAGE_KEY)).toBe(false);
  });

  it('revokes the refresh token on sign-out, then purges', async () => {
    const { session, provider, storage } = setup();
    await session.signIn();
    await session.signOut();
    expect(provider.revoked).toEqual(['refresh-1']);
    expect(storage.data.size).toBe(0);
    expect(session.getStatus()).toBe('signed-out');
    const request = await session.transport.authorize(new Request(`${API}/v1/me`));
    expect(request.headers.get('Authorization')).toBeNull();
  });

  it('purges even when the revocation fails', async () => {
    const { session, provider, storage } = setup();
    await session.signIn();
    provider.fetch.mockImplementation(async () => {
      throw new TypeError('Network request failed');
    });
    await session.signOut();
    expect(storage.data.size).toBe(0);
    expect(session.getStatus()).toBe('signed-out');
  });
});

describe('provider change by configuration only (AUT-8)', () => {
  it.each(['https://keycloak.test/realms/app', 'https://tenant.auth0.test/'])('signs in with %s', async (issuer) => {
    const { session, provider } = setup(issuer);
    await session.signIn();
    const base = issuer.replace(/\/$/, '');
    expect(provider.browser.calls[0]?.authorizationEndpoint).toBe(`${base}/auth`);
    expect(provider.fetch).toHaveBeenCalledWith(`${base}/.well-known/openid-configuration`, expect.anything());
    expect(session.getStatus()).toBe('signed-in');
  });
});
