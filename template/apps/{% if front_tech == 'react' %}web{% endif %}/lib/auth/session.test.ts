import { createApiClient } from '@/lib/api/client';
import { parseAppConfig } from '@/lib/config';

import { createBrowser } from '@/lib/testing/browser';

import { createSession } from './session';

const API = 'http://localhost:8000';
const config = parseAppConfig({ apiUrl: API });

// Back holding the web session in its HttpOnly cookie: the browser sends it
// (credentials: include); JavaScript only sees /auth/session.
function cookieBack() {
  const state = {
    authenticated: true,
    csrf: 'csrf-1',
    sessionReads: 0,
    refuseNext: 0,
    logoutStatus: 204,
    sessionStatus: 200,
  };
  let holdSession: Promise<void> | null = null;
  const calls: Request[] = [];
  const send = vi.fn(async (request: Request) => {
    calls.push(request);
    const path = new URL(request.url).pathname;
    const json = (body: unknown, status = 200) =>
      new Response(JSON.stringify(body), { status, headers: { 'Content-Type': 'application/json' } });
    if (path === '/auth/session') {
      state.sessionReads += 1;
      if (state.sessionStatus !== 200) return json({ code: 'unavailable' }, state.sessionStatus);
      const body = state.authenticated ? { authenticated: true, csrfToken: state.csrf } : { authenticated: false };
      await holdSession;
      if (holdSession) return json(body);
      return json(state.authenticated ? { authenticated: true, csrfToken: state.csrf } : { authenticated: false });
    }
    if (path === '/auth/logout') {
      if (state.logoutStatus !== 204) return json({ code: 'unavailable' }, state.logoutStatus);
      if (request.headers.get('X-CSRF-Token') !== state.csrf) return json({ code: 'csrf_failed' }, 403);
      state.authenticated = false;
      return new Response(null, { status: 204 });
    }
    if (!state.authenticated) return json({ code: 'unauthenticated' }, 401);
    if (state.refuseNext > 0) {
      state.refuseNext -= 1;
      return json({ code: 'unauthenticated' }, 401);
    }
    if (request.method !== 'GET' && request.headers.get('X-CSRF-Token') !== state.csrf) {
      return json({ code: 'csrf_failed' }, 403);
    }
    return json({ items: [], nextCursor: null });
  });
  return { state, calls, send, holdSession: (until: Promise<void>) => (holdSession = until) };
}

function spyOnBrowserStorage() {
  const writes = [vi.spyOn(Storage.prototype, 'setItem'), vi.spyOn(IDBFactory.prototype ?? {}, 'open' as never)].filter(
    Boolean,
  );
  return () => writes.reduce((n, spy) => n + spy.mock.calls.length, 0);
}

describe('two tabs, one cookie (K1)', () => {
  const settle = () => new Promise((resolve) => setTimeout(resolve, 5));
  function open(browser: ReturnType<typeof createBrowser>) {
    const channel = browser.tab();
    let visible: () => void = () => undefined;
    const session = createSession({
      config,
      fetch: (r) => browser.send(r as Request),
      channel,
      onVisible: (listener) => {
        visible = listener;
        return () => undefined;
      },
    });
    const seen: string[] = [];
    session.subscribe((status) => seen.push(status));
    return { session, seen, show: () => visible() };
  }

  it('drops the session of a tab when another tab signs another account in, without any 401', async () => {
    const browser = createBrowser();
    browser.signIn('alice');
    const a = open(browser);
    await a.session.restore();
    const before = a.session.transport.generation();
    browser.signIn('bob');
    const b = open(browser);
    await b.session.restore();
    await settle();
    expect(a.session.transport.generation()).not.toBe(before);
    expect(a.seen).toEqual(['signed-in', 'signed-out', 'signed-in']);
  });

  it('notices another account when the tab comes back to the front, even without a message', async () => {
    const browser = createBrowser();
    browser.signIn('alice');
    const a = open(browser);
    await a.session.restore();
    const before = a.session.transport.generation();
    browser.signIn('bob'); // in a window where the app is not open
    a.show();
    await settle();
    expect(a.session.transport.generation()).not.toBe(before);
  });

  it('signs a tab out when another tab signs out', async () => {
    const browser = createBrowser();
    browser.signIn('alice');
    const a = open(browser);
    const b = open(browser);
    await a.session.restore();
    await b.session.restore();
    await settle();
    expect(a.session.getStatus()).toBe('signed-in');
    await b.session.signOut();
    await settle();
    expect(a.session.getStatus()).toBe('signed-out');
  });

  const csrfOf = async (session: ReturnType<typeof open>['session']) =>
    (await session.transport.authorize(new Request(`${API}/v1/any`, { method: 'POST' }))).headers.get('X-CSRF-Token');

  it('reads the session again when another tab speaks during a reading already under way', async () => {
    const browser = createBrowser();
    browser.signIn('alice');
    const a = open(browser);
    await a.session.restore();
    await settle();
    const before = a.session.transport.generation();
    const release = browser.holdNextSessionAnswer();
    a.show();
    await settle();
    browser.signIn('bob');
    const b = open(browser);
    await b.session.restore();
    await settle();
    release();
    await settle();
    expect(a.session.transport.generation()).not.toBe(before);
    expect(a.seen).toEqual(['signed-in', 'signed-out', 'signed-in']);
    expect(await csrfOf(a.session)).toBe('csrf-bob');
  });

  it('reads the session again when another tab speaks during the restoration', async () => {
    const browser = createBrowser();
    browser.signIn('alice');
    const a = open(browser);
    const release = browser.holdNextSessionAnswer();
    const restoring = a.session.restore();
    await settle();
    browser.signIn('bob');
    const b = open(browser);
    await b.session.restore();
    await settle();
    release();
    await restoring;
    await settle();
    expect(await csrfOf(a.session)).toBe('csrf-bob');
    expect(a.session.getStatus()).toBe('signed-in');
  });

  const apiOf = (browser: ReturnType<typeof createBrowser>, session: ReturnType<typeof open>['session']) =>
    createApiClient({ baseUrl: API, transport: session.transport, fetch: (r) => browser.send(r) });
  // A modifying request outside the example: the contract may have no notes
  // (make remove-example), and the fake browser answers any path.
  const modify = (api: ReturnType<typeof apiOf>) =>
    (api.POST as unknown as (path: string, init: { body: unknown }) => Promise<unknown>)('/v1/any', { body: {} });

  it('sends nothing while the account is checked after a notice, and delivers nothing of another account', async () => {
    const browser = createBrowser();
    browser.signIn('alice');
    const a = open(browser);
    await a.session.restore();
    await settle();
    browser.signIn('bob');
    const release = browser.holdNextSessionAnswer();
    a.show();
    const sent = browser.jar.appRequests;
    const reading = apiOf(browser, a.session).GET('/v1/me');
    await settle();
    expect(browser.jar.appRequests).toBe(sent);
    release();
    await expect(reading).rejects.toMatchObject({ code: 'unauthenticated' });
    expect(browser.jar.appRequests).toBe(sent);
    expect(await csrfOf(a.session)).toBe('csrf-bob');
  });

  it('delivers nothing of a request already under way when a notice arrives, until the account is known', async () => {
    const browser = createBrowser();
    browser.signIn('alice');
    const a = open(browser);
    await a.session.restore();
    await settle();
    const answer = browser.holdNextRequest('/v1/me');
    const reading = apiOf(browser, a.session).GET('/v1/me');
    await settle();
    browser.signIn('bob');
    const release = browser.holdNextSessionAnswer();
    a.show();
    answer();
    await settle();
    release();
    await expect(reading).rejects.toMatchObject({ code: 'unauthenticated' });
  });

  it('lets the requests through once the check finds the same account', async () => {
    const browser = createBrowser();
    browser.signIn('alice');
    const a = open(browser);
    await a.session.restore();
    await settle();
    const before = a.session.transport.generation();
    const release = browser.holdNextSessionAnswer();
    a.show();
    const reading = apiOf(browser, a.session).GET('/v1/me');
    await settle();
    release();
    expect((await reading).data?.subject).toBe('alice-sub');
    expect(a.session.transport.generation()).toBe(before);
  });

  describe('a check of the account that fails (P1)', () => {
    beforeEach(() => vi.useFakeTimers());
    afterEach(() => vi.useRealTimers());
    // Past the time a reading of the session may take (10 s).
    const wait = () => vi.advanceTimersByTimeAsync(11_000);
    const failures = ['unavailable', 'network', 'silent'] as const;

    async function aliceThenBob(how: (typeof failures)[number], times = 1) {
      const browser = createBrowser();
      browser.signIn('alice');
      const a = open(browser);
      await a.session.restore();
      await wait();
      return {
        browser,
        a,
        api: apiOf(browser, a.session),
        switchTo: () => (browser.signIn('bob'), browser.failNextSessions(how, times)),
      };
    }

    // The check fails, then the retry of the request fails too: the request fails.
    it.each(failures)('sends nothing and delivers nothing while the check is %s', async (how) => {
      const { browser, a, api, switchTo } = await aliceThenBob(how, 2);
      switchTo();
      a.show();
      const sent = browser.jar.appRequests;
      const reading = api.GET('/v1/me').catch((error: unknown) => error);
      await wait();
      await wait();
      await expect(reading).resolves.toMatchObject({ code: 'network_error' });
      expect(browser.jar.appRequests).toBe(sent);
    });

    it.each(failures)('delivers nothing of a request already under way while the check is %s', async (how) => {
      const { browser, a, api, switchTo } = await aliceThenBob(how, 2);
      const answer = browser.holdNextRequest('/v1/me');
      const reading = api.GET('/v1/me').catch((error: unknown) => error);
      await wait();
      switchTo();
      a.show();
      answer();
      await wait();
      await wait();
      await expect(reading).resolves.toMatchObject({ code: 'network_error' });
    });

    it.each(failures)(
      'keeps the account unknown when the reading after a refused CSRF token is %s (R1)',
      async (how) => {
        const { browser, a, api } = await aliceThenBob(how);
        const before = a.session.transport.generation();
        browser.signIn('bob');
        browser.failNextSessions(how, 2);
        const refused = modify(api).catch(() => undefined);
        await wait();
        await refused;
        const sent = browser.jar.appRequests;
        const reading = api.GET('/v1/me').catch((error: unknown) => error);
        await wait();
        await wait();
        await expect(reading).resolves.toMatchObject({ code: 'network_error' });
        expect(browser.jar.appRequests).toBe(sent);
        const next = api.GET('/v1/me').catch((error: unknown) => error);
        await wait();
        await expect(next).resolves.toMatchObject({ code: 'unauthenticated' });
        expect(a.session.transport.generation()).not.toBe(before);
        expect((await api.GET('/v1/me')).data?.subject).toBe('bob-sub');
      },
    );

    it('keeps the account unknown when the reading after a 401 fails (R1)', async () => {
      const { browser, a, api } = await aliceThenBob('unavailable');
      const before = a.session.transport.generation();
      browser.jar.user = null;
      browser.failNextSessions('unavailable', 2);
      const refused = api.GET('/v1/me').catch(() => undefined);
      await wait();
      await refused;
      browser.signIn('bob');
      const reading = api.GET('/v1/me').catch((error: unknown) => error);
      await wait();
      await expect(reading).resolves.toMatchObject({ code: 'network_error' });
      const next = api.GET('/v1/me').catch((error: unknown) => error);
      await wait();
      await expect(next).resolves.toMatchObject({ code: 'unauthenticated' });
      expect(a.session.transport.generation()).not.toBe(before);
    });

    it('lets no late answer of an expired reading confirm the account (S1)', async () => {
      const { browser, a, api } = await aliceThenBob('unavailable');
      const before = a.session.transport.generation();
      const late = browser.holdNextSessionAnswer();
      a.show();
      await wait();
      browser.signIn('bob');
      browser.failNextSessions('unavailable', 1);
      const failed = api.GET('/v1/me').catch((error: unknown) => error);
      await wait();
      await expect(failed).resolves.toMatchObject({ code: 'network_error' });
      late();
      await wait();
      const next = api.GET('/v1/me').catch((error: unknown) => error);
      await wait();
      await expect(next).resolves.toMatchObject({ code: 'unauthenticated' });
      expect(a.session.transport.generation()).not.toBe(before);
      expect((await api.GET('/v1/me')).data?.subject).toBe('bob-sub');
    });

    it('lets no late answer confirm the account, even when no other reading started since (S1)', async () => {
      const { browser, a, api } = await aliceThenBob('unavailable');
      const before = a.session.transport.generation();
      const late = browser.holdNextSessionAnswer();
      a.show();
      await wait();
      browser.signIn('bob');
      late();
      await wait();
      const next = api.GET('/v1/me').catch((error: unknown) => error);
      await wait();
      await expect(next).resolves.toMatchObject({ code: 'unauthenticated' });
      expect(a.session.transport.generation()).not.toBe(before);
    });

    it.each(failures)('keeps the account unknown when the reading of a refused sign-out is %s (S2)', async (how) => {
      const { browser, a, api } = await aliceThenBob(how);
      const before = a.session.transport.generation();
      browser.signIn('bob');
      browser.failNextSessions(how, 2);
      const out = a.session.signOut().catch((error: unknown) => error);
      await wait();
      await expect(out).resolves.toBeInstanceOf(Error);
      const sent = browser.jar.appRequests;
      const reading = api.GET('/v1/me').catch((error: unknown) => error);
      await wait();
      await wait();
      await expect(reading).resolves.toMatchObject({ code: 'network_error' });
      expect(browser.jar.appRequests).toBe(sent);
      const next = api.GET('/v1/me').catch((error: unknown) => error);
      await wait();
      await expect(next).resolves.toMatchObject({ code: 'unauthenticated' });
      expect(a.session.transport.generation()).not.toBe(before);
    });

    it('never reads the session again during an account deletion, even with the account unknown', async () => {
      const { browser, a, api, switchTo } = await aliceThenBob('unavailable');
      switchTo();
      a.show();
      await wait();
      const reads = browser.jar.sessionReads;
      const sent = browser.jar.appRequests;
      const release = await a.session.transport.hold();
      const deletion = api.DELETE('/v1/me').catch((error: unknown) => error);
      await wait();
      await expect(deletion).resolves.toMatchObject({ code: 'network_error' });
      expect(browser.jar.sessionReads).toBe(reads);
      expect(browser.jar.appRequests).toBe(sent);
      release();
    });

    it.each(failures)('checks again at the next request once the back answers, after a check %s', async (how) => {
      const { a, api, switchTo } = await aliceThenBob(how);
      const before = a.session.transport.generation();
      switchTo();
      a.show();
      await wait();
      const next = api.GET('/v1/me').catch((error: unknown) => error);
      await wait();
      await expect(next).resolves.toMatchObject({ code: 'unauthenticated' });
      expect(a.session.transport.generation()).not.toBe(before);
      const after = await api.GET('/v1/me');
      expect(after.data?.subject).toBe('bob-sub');
    });
  });

  it('holds the other requests while the reading after a refused CSRF token is under way (R1)', async () => {
    const browser = createBrowser();
    browser.signIn('alice');
    const a = open(browser);
    await a.session.restore();
    await settle();
    const before = a.session.transport.generation();
    const api = apiOf(browser, a.session);
    browser.signIn('bob');
    const answer = browser.holdNextSessionAnswer();
    const refused = modify(api).catch((error: unknown) => error);
    await settle();
    const sent = browser.jar.appRequests;
    const reading = api.GET('/v1/me').catch((error: unknown) => error);
    await settle();
    expect(browser.jar.appRequests).toBe(sent);
    answer();
    await expect(reading).resolves.toMatchObject({ code: 'unauthenticated' });
    await expect(refused).resolves.toMatchObject({ code: 'unauthenticated' });
    expect(a.session.transport.generation()).not.toBe(before);
  });

  it('reads the session once at a time: a renewal during the restoration shares its reading', async () => {
    const browser = createBrowser();
    const a = open(browser);
    const answer = browser.holdNextSessionAnswer();
    const restoring = a.session.restore();
    await settle();
    const reading = apiOf(browser, a.session).GET('/v1/me');
    await settle();
    expect(browser.jar.sessionReads).toBe(1);
    answer();
    await restoring;
    await reading;
    expect(browser.jar.sessionReads).toBe(1);
  });

  it('holds the other requests while a refused sign-out reads the session again (S2)', async () => {
    const browser = createBrowser();
    browser.signIn('alice');
    const a = open(browser);
    await a.session.restore();
    await settle();
    const before = a.session.transport.generation();
    const api = apiOf(browser, a.session);
    browser.signIn('bob');
    const answer = browser.holdNextSessionAnswer();
    const out = a.session.signOut().catch((error: unknown) => error);
    await settle();
    const sent = browser.jar.appRequests;
    const reading = api.GET('/v1/me').catch((error: unknown) => error);
    await settle();
    expect(browser.jar.appRequests).toBe(sent);
    answer();
    await expect(reading).resolves.toMatchObject({ code: 'unauthenticated' });
    await out;
    expect(a.session.transport.generation()).not.toBe(before);
  });

  it('keeps a notice received during an account deletion, and checks the account once the requests go again (Q1)', async () => {
    const browser = createBrowser();
    browser.signIn('alice');
    const a = open(browser);
    await a.session.restore();
    await settle();
    const before = a.session.transport.generation();
    const reads = browser.jar.sessionReads;
    const release = await a.session.transport.hold();
    browser.signIn('bob');
    a.show();
    await settle();
    expect(browser.jar.sessionReads).toBe(reads);
    release();
    const reading = apiOf(browser, a.session)
      .GET('/v1/me')
      .catch((error: unknown) => error);
    await expect(reading).resolves.toMatchObject({ code: 'unauthenticated' });
    expect(a.session.transport.generation()).not.toBe(before);
    expect((await apiOf(browser, a.session).GET('/v1/me')).data?.subject).toBe('bob-sub');
  });

  it('keeps a notice received during a reading that an account deletion then waits for (Q1)', async () => {
    const browser = createBrowser();
    browser.signIn('alice');
    const a = open(browser);
    await a.session.restore();
    await settle();
    const before = a.session.transport.generation();
    const answer = browser.holdNextSessionAnswer();
    a.show();
    await settle();
    browser.signIn('bob');
    a.show();
    const holding = a.session.transport.hold();
    answer();
    const release = await holding;
    release();
    const reading = apiOf(browser, a.session)
      .GET('/v1/me')
      .catch((error: unknown) => error);
    await expect(reading).resolves.toMatchObject({ code: 'unauthenticated' });
    expect(a.session.transport.generation()).not.toBe(before);
    expect((await apiOf(browser, a.session).GET('/v1/me')).data?.subject).toBe('bob-sub');
  });

  it('does not read again, after a notice, once an account deletion has begun', async () => {
    const browser = createBrowser();
    browser.signIn('alice');
    const a = open(browser);
    await a.session.restore();
    await settle();
    const release = browser.holdNextSessionAnswer();
    a.show();
    await settle();
    a.show();
    const held = a.session.transport.hold();
    const reads = browser.jar.sessionReads;
    release();
    await held;
    await settle();
    expect(browser.jar.sessionReads).toBe(reads);
  });

  it('reads nothing while an account is being deleted, whatever another tab says or when the tab comes back', async () => {
    const browser = createBrowser();
    browser.signIn('alice');
    const a = open(browser);
    const b = open(browser);
    await a.session.restore();
    await b.session.restore();
    await settle();
    const reads = browser.jar.sessionReads;
    await a.session.transport.hold();
    browser.signIn('bob');
    b.session.transport.renew(new Request(`${API}/v1/me`)).catch(() => undefined);
    await settle();
    expect(browser.jar.sessionReads).toBe(reads + 1);
    a.show();
    await settle();
    expect(browser.jar.sessionReads).toBe(reads + 1);
    expect(a.session.getStatus()).toBe('signed-in');
  });

  it('keeps nothing of a request sent under the previous account: answer, or replay after a refused CSRF token', async () => {
    const browser = createBrowser();
    browser.signIn('alice');
    const a = open(browser);
    await a.session.restore();
    const api = createApiClient({ baseUrl: API, transport: a.session.transport, fetch: (r) => browser.send(r) });
    browser.signIn('bob');
    const deletion = await api.DELETE('/v1/me').catch((error: unknown) => error);
    expect(deletion).toMatchObject({ code: 'unauthenticated' });
    expect(browser.jar.user).toBe('bob');
    const read = await api.GET('/v1/me');
    expect(read.data).toMatchObject({ subject: 'bob-sub' });
  });

  it('does not tell the other tabs anything personal, and stays quiet when nothing changed', async () => {
    const browser = createBrowser();
    browser.signIn('alice');
    const posted: unknown[] = [];
    const channel = browser.tab();
    const session = createSession({
      config,
      fetch: (r) => browser.send(r as Request),
      channel: { ...channel, post: (...args: unknown[]) => void posted.push(args) },
      onVisible: () => () => undefined,
    });
    await session.restore();
    await session.transport.renew(new Request(`${API}/v1/me`));
    expect(posted).toEqual([[]]);
  });
});

describe('web session (AUT-6)', () => {
  beforeAll(() => {
    // jsdom has no IndexedDB: a minimal factory lets the test watch it.
    if (typeof globalThis.IDBFactory === 'undefined') {
      (globalThis as Record<string, unknown>).IDBFactory = class {
        open() {
          return {};
        }
      };
    }
  });

  it('reads the session from the back, with the cookie, and never stores anything in the browser', async () => {
    const back = cookieBack();
    const writes = spyOnBrowserStorage();
    const session = createSession({ config, fetch: (r) => back.send(r as Request) });
    await session.restore();
    expect(session.getStatus()).toBe('signed-in');
    expect(back.calls[0]?.credentials).toBe('include');
    const api = createApiClient({ baseUrl: API, transport: session.transport, fetch: back.send });
    await api.GET('/v1/me');
    await api.DELETE('/v1/me');
    expect(writes()).toBe(0);
    expect(localStorage.length).toBe(0);
    expect(sessionStorage.length).toBe(0);
    expect(document.cookie).toBe('');
  });

  it('sends the CSRF token on modifying requests only', async () => {
    const back = cookieBack();
    const session = createSession({ config, fetch: (r) => back.send(r as Request) });
    await session.restore();
    const api = createApiClient({ baseUrl: API, transport: session.transport, fetch: back.send });
    await api.GET('/v1/me');
    await api.DELETE('/v1/me');
    // Every modifying method, whatever the route.
    for (const method of ['POST', 'PATCH', 'PUT']) {
      await back.send(await session.transport.authorize(new Request(`${API}/v1/any`, { method })));
    }
    const byMethod = back.calls
      .filter((r) => new URL(r.url).pathname.startsWith('/v1/'))
      .map((r) => [r.method, r.headers.get('X-CSRF-Token'), r.credentials]);
    expect(byMethod.map(([method, csrf]) => [method, csrf])).toEqual([
      ['GET', null],
      ['DELETE', 'csrf-1'],
      ['POST', 'csrf-1'],
      ['PATCH', 'csrf-1'],
      ['PUT', 'csrf-1'],
    ]);
    expect(byMethod.slice(0, 2).every(([, , credentials]) => credentials === 'include')).toBe(true);
  });

  it('starts the sign-in on the back, never in JavaScript', async () => {
    const navigate = vi.fn();
    const session = createSession({ config, fetch: vi.fn(), navigate });
    session.signIn();
    expect(navigate).toHaveBeenCalledWith(`${API}/auth/login`);
  });

  it('reads the session once for concurrent 401s, then replays', async () => {
    const back = cookieBack();
    const session = createSession({ config, fetch: (r) => back.send(r as Request) });
    await session.restore();
    const api = createApiClient({ baseUrl: API, transport: session.transport, fetch: back.send });
    back.state.refuseNext = 2;
    const results = await Promise.all([api.GET('/v1/me'), api.GET('/v1/me')]);
    expect(results.map((r) => r.response.status)).toEqual([200, 200]);
    expect(back.state.sessionReads).toBe(2);
  });

  it('signs out when the back has closed the session', async () => {
    const back = cookieBack();
    const session = createSession({ config, fetch: (r) => back.send(r as Request) });
    await session.restore();
    back.state.authenticated = false;
    const api = createApiClient({ baseUrl: API, transport: session.transport, fetch: back.send });
    const result = await api.GET('/v1/me');
    expect(result.response.status).toBe(401);
    expect(session.getStatus()).toBe('signed-out');
  });

  it('closes the session on the back at sign-out, with the CSRF token', async () => {
    const back = cookieBack();
    const session = createSession({ config, fetch: (r) => back.send(r as Request) });
    await session.restore();
    await session.signOut();
    expect(back.state.authenticated).toBe(false);
    expect(session.getStatus()).toBe('signed-out');
    const request = await session.transport.authorize(new Request(`${API}/v1/me`, { method: 'DELETE' }));
    expect(request.headers.get('X-CSRF-Token')).toBeNull();
  });

  it('reports a sign-out that the back did not perform: the session is still open', async () => {
    const back = cookieBack();
    let offline = false;
    const session = createSession({
      config,
      fetch: (r) => (offline ? Promise.reject(new TypeError('Failed to fetch')) : back.send(r as Request)),
    });
    await session.restore();
    offline = true;
    await expect(session.signOut()).rejects.toThrow();
    expect(session.getStatus()).toBe('signed-in');
  });

  it('reads a new CSRF token and tries once more when the back refuses the sign-out', async () => {
    const back = cookieBack();
    const session = createSession({ config, fetch: (r) => back.send(r as Request) });
    await session.restore();
    back.state.csrf = 'csrf-2';
    await session.signOut();
    expect(back.state.authenticated).toBe(false);
    expect(session.getStatus()).toBe('signed-out');
  });

  it('never reads /auth/session while an account is being deleted: the back would register it again (A1)', async () => {
    const back = cookieBack();
    const session = createSession({ config, fetch: (r) => back.send(r as Request) });
    await session.restore();
    session.transport.hold();
    for (const status of [503, 403]) {
      back.state.logoutStatus = status;
      await expect(session.signOut()).rejects.toThrow();
    }
    expect(back.state.sessionReads).toBe(1);
    await expect(session.transport.renew(new Request(`${API}/v1/me`))).resolves.toBe(false);
    expect(back.state.sessionReads).toBe(1);
    back.state.logoutStatus = 204;
    await session.signOut();
    expect(back.state.sessionReads).toBe(1);
    expect(session.getStatus()).toBe('signed-out');
  });

  it('waits for a reading of the session already sent before an account deletion (E1)', async () => {
    const back = cookieBack();
    const session = createSession({ config, fetch: (r) => back.send(r as Request) });
    let release: () => void = () => undefined;
    back.holdSession(new Promise<void>((resolve) => (release = resolve)));
    const reading = session.restore();
    let held = false;
    const hold = session.transport.hold().then((open) => {
      held = true;
      return open;
    });
    await new Promise((resolve) => setTimeout(resolve, 5));
    expect(held).toBe(false);
    release();
    await reading;
    (await hold)();
    expect(held).toBe(true);
  });

  it('gives nothing of a request to the next user: answer after a sign-out (B2)', async () => {
    const back = cookieBack();
    const session = createSession({ config, fetch: (r) => back.send(r as Request) });
    await session.restore();
    let release: () => void = () => undefined;
    const gate = new Promise<void>((resolve) => (release = resolve));
    const send = vi.fn(async () => {
      await gate;
      return new Response('{}', { status: 200, headers: { 'Content-Type': 'application/json' } });
    });
    const api = createApiClient({ baseUrl: API, transport: session.transport, fetch: send });
    const pending = api.GET('/v1/me').catch((error: unknown) => error);
    await new Promise((resolve) => setTimeout(resolve, 0));
    await session.signOut();
    release();
    await expect(pending).resolves.toMatchObject({ code: 'unauthenticated' });
  });

  it('treats another session of the same browser as another user: nothing is replayed, caches are dropped', async () => {
    const back = cookieBack();
    const session = createSession({ config, fetch: (r) => back.send(r as Request) });
    await session.restore();
    const api = createApiClient({ baseUrl: API, transport: session.transport, fetch: back.send });
    const seen: string[] = [];
    session.subscribe((status) => seen.push(status));
    back.state.csrf = 'csrf-of-bob'; // Bob signed in from another tab
    back.state.refuseNext = 1;
    expect((await api.DELETE('/v1/me')).response.status).toBe(401);
    expect(back.calls.filter((r) => r.method === 'DELETE')).toHaveLength(1);
    expect(seen).toEqual(['signed-out', 'signed-in']);
    back.state.csrf = 'csrf-of-carol';
    await expect(session.transport.renew(new Request(`${API}/v1/me`))).resolves.toBe(false);
  });

  it('does not take a server failure for a closed session (A2)', async () => {
    const back = cookieBack();
    const session = createSession({ config, fetch: (r) => back.send(r as Request) });
    await session.restore();
    back.state.logoutStatus = 503;
    back.state.sessionStatus = 503;
    await expect(session.signOut()).rejects.toThrow();
    await expect(session.transport.renew(new Request(`${API}/v1/me`))).resolves.toBe(false);
    expect(session.getStatus()).toBe('signed-in');
    expect(back.state.authenticated).toBe(true);
  });

  it('ignores a session answer that arrives after the sign-out (A3)', async () => {
    const back = cookieBack();
    const session = createSession({ config, fetch: (r) => back.send(r as Request) });
    await session.restore();
    let release: () => void = () => undefined;
    back.holdSession(new Promise<void>((resolve) => (release = resolve)));
    const late = session.transport.renew(new Request(`${API}/v1/me`));
    await session.signOut();
    release();
    await expect(late).resolves.toBe(false);
    expect(session.getStatus()).toBe('signed-out');
  });

  describe('nothing waits for ever (H1)', () => {
    beforeEach(() => vi.useFakeTimers());
    afterEach(() => vi.useRealTimers());

    it('starts signed out, and tells a failed sign-out, when the back does not answer', async () => {
      const back = cookieBack();
      let silent = false;
      const session = createSession({
        config,
        fetch: (r) => (silent ? new Promise(() => undefined) : back.send(r as Request)),
      });
      await session.restore();
      silent = true;
      const out = session.signOut().catch((error: unknown) => error);
      await vi.advanceTimersByTimeAsync(20_000);
      await expect(out).resolves.toBeInstanceOf(Error);
      expect(session.getStatus()).toBe('signed-in');
      const started = createSession({ config, fetch: () => new Promise(() => undefined) });
      const restored = started.restore();
      await vi.advanceTimersByTimeAsync(20_000);
      await restored;
      expect(started.getStatus()).toBe('unavailable');
    });
  });

  // A failed reading says nothing of the session: neither signed in nor signed out (R1-8).
  it('is unavailable, not signed out, when the back cannot be reached, and restores again on request (R1-8)', async () => {
    const back = cookieBack();
    let down = true;
    const session = createSession({
      config,
      fetch: vi.fn(async (r: RequestInfo | URL) => {
        if (down) throw new TypeError('Failed to fetch');
        return back.send(r as Request);
      }),
    });
    await session.restore();
    expect(session.getStatus()).toBe('unavailable');
    await expect(session.transport.renew(new Request(`${API}/v1/me`))).resolves.toBe(false);
    down = false;
    const again = session.restore();
    expect(session.getStatus()).toBe('restoring');
    await again;
    expect(session.getStatus()).toBe('signed-in');
  });

  it.each([
    ['an empty object', {}],
    ['a session without CSRF token', { authenticated: true }],
    ['a non-boolean state', { authenticated: 'yes', csrfToken: 'x' }],
  ])('is unavailable, not signed out, when the session answer is %s (R2-4)', async (_, body) => {
    let malformed = true;
    const back = cookieBack();
    const session = createSession({
      config,
      fetch: vi.fn(async (r: RequestInfo | URL) =>
        malformed && new URL((r as Request).url).pathname === '/auth/session'
          ? new Response(JSON.stringify(body), { status: 200, headers: { 'Content-Type': 'application/json' } })
          : back.send(r as Request),
      ),
    });
    await session.restore();
    expect(session.getStatus()).toBe('unavailable');
    malformed = false;
    await session.restore();
    expect(session.getStatus()).toBe('signed-in');
  });

  it.each([503, 500])('is unavailable when the back answers %i to the first reading (R1-8)', async (status) => {
    const back = cookieBack();
    back.state.sessionStatus = status;
    const session = createSession({ config, fetch: (r) => back.send(r as Request) });
    await session.restore();
    expect(session.getStatus()).toBe('unavailable');
  });
});
