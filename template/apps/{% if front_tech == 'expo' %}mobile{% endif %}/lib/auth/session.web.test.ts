import { createApiClient } from '@/lib/api/client';
import { parseAppConfig } from '@/lib/config';

import { createSession } from './session.web';

const API = 'http://localhost:8000';
const config = parseAppConfig({
  apiUrl: API,
  oidcIssuer: 'http://localhost:8080/realms/app',
  oidcClientId: 'app',
  redirectScheme: 'com.example.app',
});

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
  const send = jest.fn(async (request: Request) => {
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
  const writes = [
    jest.spyOn(Storage.prototype, 'setItem'),
    jest.spyOn(IDBFactory.prototype ?? {}, 'open' as never),
  ].filter(Boolean);
  return () => writes.reduce((n, spy) => n + spy.mock.calls.length, 0);
}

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
    const navigate = jest.fn();
    const session = createSession({ config, fetch: jest.fn(), navigate });
    await expect(session.signIn()).resolves.toBe('redirected');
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
    const send = jest.fn(async () => {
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
    beforeEach(() => jest.useFakeTimers());
    afterEach(() => jest.useRealTimers());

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
      await jest.advanceTimersByTimeAsync(20_000);
      await expect(out).resolves.toBeInstanceOf(Error);
      expect(session.getStatus()).toBe('signed-in');
      const started = createSession({ config, fetch: () => new Promise(() => undefined) });
      const restored = started.restore();
      await jest.advanceTimersByTimeAsync(20_000);
      await restored;
      expect(started.getStatus()).toBe('signed-out');
    });
  });

  it('is signed out when the back cannot be reached', async () => {
    const session = createSession({
      config,
      fetch: jest.fn(async () => {
        throw new TypeError('Failed to fetch');
      }),
    });
    await session.restore();
    expect(session.getStatus()).toBe('signed-out');
    await expect(session.transport.renew(new Request(`${API}/v1/me`))).resolves.toBe(false);
  });
});
