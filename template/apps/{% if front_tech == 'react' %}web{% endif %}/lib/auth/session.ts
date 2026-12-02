import createClient from 'openapi-fetch';

import type { paths } from '@api-client/schema';
import type { AuthTransport } from '@/lib/api/client';
import { ApiError } from '@/lib/api/errors';
import { within } from '@/lib/api/within';
import type { AppConfig } from '@/lib/config';

import { createGate, createStatus, singleFlight, type Session } from './types';

// Web session (AUT-6): the back holds the session in its HttpOnly, Secure,
// SameSite cookie; JavaScript never sees a token and nothing is written to
// localStorage, sessionStorage or IndexedDB. Modifying requests carry the CSRF
// token of /auth/session, kept in memory only.
const TIMEOUT_MS = 10_000;
const SAFE_METHODS = new Set(['GET', 'HEAD', 'OPTIONS']);

// What the tabs of one browser tell each other: only that the session may have
// changed, nothing personal; each tab then reads /auth/session itself.
export interface SessionChannel {
  post(): void;
  subscribe(listener: () => void): () => void;
}

function browserChannel(): SessionChannel {
  if (typeof BroadcastChannel === 'undefined') return { post: () => undefined, subscribe: () => () => undefined };
  const channel = new BroadcastChannel('app-session');
  return {
    post: () => channel.postMessage('changed'),
    subscribe(listener) {
      channel.addEventListener('message', listener);
      return () => channel.removeEventListener('message', listener);
    },
  };
}

function whenVisible(listener: () => void): () => void {
  if (typeof document === 'undefined') return () => undefined;
  const onChange = () => {
    if (document.visibilityState === 'visible') listener();
  };
  document.addEventListener('visibilitychange', onChange);
  return () => document.removeEventListener('visibilitychange', onChange);
}

export interface WebSessionDeps {
  config: AppConfig;
  fetch?: typeof fetch;
  navigate?: (url: string) => void;
  channel?: SessionChannel;
  onVisible?: (listener: () => void) => () => void;
}

// The cookie belongs to the browser, not to the tab: another tab, or another window,
// may sign another account in at any time. The account of /auth/session is the
// identity of this session: when it changes, whatever the way it is noticed (a
// message of another tab, the tab coming back to the front, a refused CSRF token,
// a 401), this session ends here (generation, hence its cache) and the new one starts.
export function createSession({
  config,
  fetch: send = (input, init) => fetch(input, init),
  navigate = (url) => window.location.assign(url),
  channel = browserChannel(),
  onVisible = whenVisible,
}: WebSessionDeps): Session {
  const status = createStatus('restoring');
  const gate = createGate();
  const auth = createClient<paths>({ baseUrl: config.apiUrl, credentials: 'include', fetch: (r) => send(r) });
  let csrfToken: string | null = null;
  // Account and CSRF token of the session in use; undefined before the first reading.
  let identity: string | null | undefined;

  // Changes at every end of session: an answer of an earlier reading is then ignored.
  let generation = 0;
  // Counts the notices of another tab or of the return to the front: a reading under
  // way when one arrives may describe a session that is no longer in the cookie.
  let notices = 0;
  // Numbers the readings of the session: the last one started is the current one.
  let readings = 0;
  // The check started by the last notice: requests and answers wait for it. Until a
  // check succeeds, the account is unknown: nothing is sent nor delivered.
  let checking: Promise<unknown> = Promise.resolve();
  let unknown = false;

  // Whether the back says the session is open; throws when it does not say. Never
  // called while an account is being deleted: the back registers the account
  // again at any reading of a session still open.
  // A reading that expires goes on: it is made out of date, and its late answer
  // then changes nothing.
  const load = () =>
    within(gate.track(readSession()), TIMEOUT_MS, () => {
      readings += 1;
      return new Error('the back does not answer');
    });

  async function readSession(): Promise<boolean> {
    const reading = (readings += 1);
    const started = generation;
    const noticed = notices;
    const { data, response } = await auth.GET('/auth/session');
    // Only the current reading may tell the account: one that expired, or that a
    // newer one replaced, says nothing.
    if (reading !== readings) return false;
    if (!response.ok || !data) throw new Error(`session not readable (${response.status})`);
    // Only an answer of the contract says signed in or signed out; anything else says
    // nothing of the session (it is then unavailable, or its account unknown).
    const valid =
      data.authenticated === false ||
      (data.authenticated === true && typeof data.csrfToken === 'string' && data.csrfToken !== '');
    if (!valid) throw new Error('session answer outside the contract');
    if (started !== generation) return false;
    // Another tab spoke meanwhile: this answer may be out of date. Read again, never
    // during an account deletion: the account then stays unknown until the requests
    // go again, and the first of them checks it.
    if (noticed !== notices) {
      if (!gate.isClosed()) return readSession();
      unknown = true;
      return false;
    }
    const signedIn = data.authenticated === true && typeof data.csrfToken === 'string';
    const next = signedIn ? `${data.user?.id ?? ''}:${data.csrfToken}` : null;
    const changed = next !== identity;
    const replaced = changed && identity !== undefined && identity !== null;
    identity = next;
    csrfToken = signedIn ? (data.csrfToken ?? null) : null;
    if (changed && identity !== undefined) generation += 1;
    if (replaced) status.set('signed-out');
    status.set(signedIn ? 'signed-in' : 'signed-out');
    if (changed) channel.post();
    unknown = false;
    return signedIn && !replaced;
  }

  // One reading at a time. Every reading is a check of the account, whatever starts
  // it (a notice of another tab, the tab back to the front, a 401, a refused CSRF
  // token): requests and answers wait for it, and one that fails leaves the account
  // unknown. A reading that succeeds, up to date, tells the account again.
  const readOnce = singleFlight(load);
  const verify = (): Promise<boolean> => {
    const reading = readOnce();
    checking = reading.then(
      () => undefined,
      () => {
        unknown = true;
      },
    );
    return reading;
  };
  // Another tab or window may have changed the session.
  const check = () => {
    notices += 1;
    if (status.get() === 'restoring' || status.get() === 'unavailable') return;
    // During an account deletion nothing reads the session: the notice is kept.
    if (gate.isClosed()) unknown = true;
    else void verify().catch(() => undefined);
  };
  channel.subscribe(check);
  onVisible(check);

  // On a 401 the back has already tried to refresh the session: one shared
  // reading of /auth/session says whether a replay can succeed.
  const renew = singleFlight(async () => {
    if (gate.isClosed()) return false;
    try {
      return await verify();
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
    // Bounded: the reading of the session gives up after TIMEOUT_MS.
    // A failed check is tried again by the next request, never during an account
    // deletion; while it fails, the request fails as a network error.
    settled: async () => {
      await checking;
      if (unknown && !gate.isClosed()) await verify().catch(() => undefined);
      if (unknown) throw ApiError.network();
    },
  };

  return {
    transport,
    getStatus: status.get,
    subscribe: status.subscribe,
    // A failed first reading says nothing of the session: the status is `unavailable`
    // (never `signed-out`), and the screen offers to try again.
    async restore() {
      if (status.get() === 'unavailable') status.set('restoring');
      try {
        await readOnce();
      } catch {
        if (status.get() === 'restoring') status.set('unavailable');
      }
    },
    // The sign-in happens on the back and at the identity provider: the page leaves
    // for /auth/login, a fixed address of the configuration (ASVS V5.1.5).
    signIn() {
      navigate(`${config.apiUrl}/auth/login`);
    },
    // Throws when the back did not close the session: it is still open in the
    // browser, so the user stays signed in and is told so. A refused CSRF token is
    // read again once, except while an account is being deleted.
    async signOut() {
      let result = await closeSession();
      if (result === 'csrf' && !gate.isClosed()) {
        // A check of the account like any other: requests wait for it, and if it
        // fails the account stays unknown.
        await verify().catch(() => undefined);
        result = csrfToken ? await closeSession() : 'closed';
      }
      if (result !== 'closed') throw new Error('the back did not close the session');
      generation += 1;
      identity = null;
      csrfToken = null;
      gate.open();
      status.set('signed-out');
      channel.post();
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
