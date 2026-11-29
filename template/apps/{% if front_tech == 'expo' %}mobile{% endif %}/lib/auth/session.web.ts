import createClient from 'openapi-fetch';

import type { paths } from '@api-client/schema';
import type { AuthTransport } from '@/lib/api/client';
import { within } from '@/lib/api/within';
import type { AppConfig } from '@/lib/config';

import { createGate, createStatus, singleFlight, type Session } from './types';

// Web session (AUT-6): the back holds the session in its HttpOnly, Secure,
// SameSite cookie; JavaScript never sees a token and nothing is written to
// localStorage, sessionStorage or IndexedDB. Modifying requests carry the CSRF
// token of /auth/session, kept in memory only.
const TIMEOUT_MS = 10_000;
const SAFE_METHODS = new Set(['GET', 'HEAD', 'OPTIONS']);

export interface WebSessionDeps {
  config: AppConfig;
  fetch?: typeof fetch;
  navigate?: (url: string) => void;
}

export function createSession({
  config,
  fetch: send = (input, init) => fetch(input, init),
  navigate = (url) => window.location.assign(url),
}: WebSessionDeps): Session {
  const status = createStatus('restoring');
  const gate = createGate();
  const auth = createClient<paths>({ baseUrl: config.apiUrl, credentials: 'include', fetch: (r) => send(r) });
  let csrfToken: string | null = null;

  // Changes at every sign-out: an answer of an earlier reading is then ignored.
  let generation = 0;

  // Whether the back says the session is open; throws when it does not say. Never
  // called while an account is being deleted: the back registers the account
  // again at any reading of a session still open.
  const load = () => within(gate.track(readSession()), TIMEOUT_MS, () => new Error('the back does not answer'));

  async function readSession(): Promise<boolean> {
    const started = generation;
    const { data, response } = await auth.GET('/auth/session');
    if (!response.ok || !data) throw new Error(`session not readable (${response.status})`);
    if (started !== generation) return false;
    const signedIn = data.authenticated === true && typeof data.csrfToken === 'string';
    const next = signedIn ? (data.csrfToken ?? null) : null;
    // The session ended, or the browser now holds another one (another tab): its
    // requests and caches are not those of the previous one.
    const replaced = csrfToken !== null && next !== csrfToken;
    csrfToken = next;
    if (replaced) {
      generation += 1;
      status.set('signed-out');
    }
    status.set(signedIn ? 'signed-in' : 'signed-out');
    return signedIn && !replaced;
  }

  // On a 401 the back has already tried to refresh the session: one shared
  // reading of /auth/session says whether a replay can succeed. A back that does
  // not answer leaves the state as it is.
  const renew = singleFlight(async () => {
    if (gate.isClosed()) return false;
    try {
      return await load();
    } catch {
      return false;
    }
  });

  const transport: AuthTransport = {
    credentials: 'include',
    async authorize(request) {
      gate.check(request);
      if (!SAFE_METHODS.has(request.method) && csrfToken) request.headers.set('X-CSRF-Token', csrfToken);
      return request;
    },
    renew,
    hold: gate.hold,
    track: gate.track,
    generation: () => generation,
  };

  return {
    transport,
    getStatus: status.get,
    subscribe: status.subscribe,
    async restore() {
      try {
        await load();
      } catch {
        status.set('signed-out');
      }
    },
    async signIn() {
      navigate(`${config.apiUrl}/auth/login`);
      return 'redirected';
    },
    // Nothing is kept on the device: nothing to erase.
    purgePending: () => false,
    subscribePurge: () => () => undefined,
    retryPurge: async () => true,
    // Throws when the back did not close the session: it is still open in the
    // browser, so the user stays signed in and is told so. A refused CSRF token is
    // read again once, except while an account is being deleted.
    async signOut() {
      let result = await closeSession();
      if (result === 'csrf' && !gate.isClosed()) {
        await load();
        result = csrfToken ? await closeSession() : 'closed';
      }
      if (result !== 'closed') throw new Error('the back did not close the session');
      generation += 1;
      csrfToken = null;
      gate.open();
      status.set('signed-out');
    },
  };

  async function closeSession(): Promise<'closed' | 'csrf' | 'failed'> {
    const headers = csrfToken ? { 'X-CSRF-Token': csrfToken } : {};
    const call = auth.POST('/auth/logout', { headers });
    const { response } = await within(call, TIMEOUT_MS, () => new Error('the back does not answer'));
    if (response.ok || response.status === 401) return 'closed';
    return response.status === 403 ? 'csrf' : 'failed';
  }
}
