import type { components } from '@api-client/schema';

type User = components['schemas']['User'];

// One browser: tabs that share the cookie of the back and talk through a channel,
// as BroadcastChannel does (a message reaches the other tabs, not the sender).
export function createBrowser() {
  const listeners = new Set<{ tab: number; listener: () => void }>();
  const users: Record<string, User> = {};
  const jar = { user: null as string | null, csrf: 'csrf-0', sessionReads: 0, appRequests: 0 };
  let tabs = 0;
  // Answer of the next reading of the session: computed when the request arrives,
  // delivered when the test releases it (a slow network).
  let held: Promise<void> | null = null;
  // Requests of the app held before the back reads the cookie, by path.
  const waiting = new Map<string, Promise<void>>();
  // How the next reading of the session fails, if it does.
  let failure: 'unavailable' | 'network' | 'silent' | null = null;
  let failures = 0;
  const json = (body: unknown, status = 200) =>
    new Response(JSON.stringify(body), { status, headers: { 'Content-Type': 'application/json' } });
  const user = (name: string): User =>
    (users[name] ??= {
      id: `00000000-0000-4000-8000-${String(Object.keys(users).length + 1).padStart(12, '0')}`,
      issuer: 'http://localhost:8080/realms/app',
      subject: `${name}-sub`,
      roles: ['user'],
      createdAt: '2026-01-01T00:00:00Z',
    });
  async function send(request: Request): Promise<Response> {
    const path = new URL(request.url).pathname;
    if (path === '/auth/session') {
      jar.sessionReads += 1;
      const failing = failures > 0 ? failure : null;
      failures -= 1;
      if (failing === 'unavailable') return json({ code: 'unavailable' }, 503);
      if (failing === 'network') throw new TypeError('Network request failed');
      if (failing === 'silent') return new Promise<Response>(() => undefined);
      const answer = json(
        jar.user ? { authenticated: true, csrfToken: jar.csrf, user: user(jar.user) } : { authenticated: false },
      );
      const wait = held;
      held = null;
      if (wait) await wait;
      return answer;
    }
    if (path === '/auth/logout') {
      if (request.headers.get('X-CSRF-Token') !== jar.csrf) return json({ code: 'csrf_failed' }, 403);
      jar.user = null;
      return new Response(null, { status: 204 });
    }
    jar.appRequests += 1;
    const before = waiting.get(path);
    waiting.delete(path);
    if (before) await before;
    if (!jar.user) return json({ code: 'unauthenticated' }, 401);
    if (request.method !== 'GET' && request.headers.get('X-CSRF-Token') !== jar.csrf) {
      return json({ code: 'csrf_failed' }, 403);
    }
    return json(user(jar.user));
  }
  return {
    jar,
    send,
    holdNextSessionAnswer(): () => void {
      let release: () => void = () => undefined;
      held = new Promise<void>((resolve) => (release = resolve));
      return release;
    },
    failNextSessions(how: 'unavailable' | 'network' | 'silent', times = 1) {
      failure = how;
      failures = times;
    },
    holdNextRequest(path: string): () => void {
      let release: () => void = () => undefined;
      waiting.set(path, new Promise<void>((resolve) => (release = resolve)));
      return release;
    },
    // The cookie now holds another session, as after a sign-in in any tab.
    signIn(name: string) {
      jar.user = name;
      jar.csrf = `csrf-${name}`;
    },
    tab() {
      const id = (tabs += 1);
      return {
        post: () => {
          for (const entry of listeners) if (entry.tab !== id) setTimeout(entry.listener, 0);
        },
        subscribe: (listener: () => void) => {
          const entry = { tab: id, listener };
          listeners.add(entry);
          return () => listeners.delete(entry);
        },
      };
    },
  };
}
