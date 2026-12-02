import { isDeletion, type AuthTransport } from '@/lib/api/client';
import { ApiError } from '@/lib/api/errors';

export type SessionStatus = 'restoring' | 'signed-out' | 'signed-in';

export type SignInResult = 'signed-in' | 'cancelled' | 'redirected';

// One interface, one implementation per platform (rule tech-expo.md):
// session.native.ts (iOS, Android: tokens in the secure storage) and
// session.web.ts (web: HttpOnly cookie of the back, no token in JavaScript).
export interface Session {
  readonly transport: AuthTransport;
  getStatus(): SessionStatus;
  subscribe(listener: (status: SessionStatus) => void): () => void;
  restore(): Promise<void>;
  signIn(): Promise<SignInResult>;
  // Revokes on the server, then purges everything kept locally.
  signOut(): Promise<void>;
  // The device refused to erase the session: the user is signed out all the same,
  // is told so, and can ask for it again (true once erased).
  purgePending(): boolean;
  subscribePurge(listener: () => void): () => void;
  retryPurge(): Promise<boolean>;
}

export class SignInError extends Error {
  override name = 'SignInError';
  constructor(readonly reason: string) {
    super(`sign-in failed: ${reason}`);
  }
}

// Status holder shared by both implementations: subscribers are told of every change.
export function createStatus(initial: SessionStatus) {
  let status = initial;
  const listeners = new Set<(status: SessionStatus) => void>();
  return {
    get: () => status,
    set(next: SessionStatus) {
      if (next === status) return;
      status = next;
      for (const listener of listeners) listener(next);
    },
    subscribe(listener: (status: SessionStatus) => void) {
      listeners.add(listener);
      return () => listeners.delete(listener);
    },
  };
}

// One promise for concurrent callers: a single renewal at a time (rule stack-auth.md).
export function singleFlight<T>(run: () => Promise<T>): () => Promise<T> {
  let current: Promise<T> | null = null;
  return () => {
    current ??= run().finally(() => {
      current = null;
    });
    return current;
  };
}

// How long an account deletion waits for the requests already sent.
export const HOLD_TIMEOUT_MS = 10_000;

// Gate of AuthTransport.hold: while closed, only the account deletion goes through.
// Requests already sent are counted, since cancelling them does not stop the back
// from serving them, and the back registers an account again at any request.
export function createGate() {
  // The last one to close the gate; an earlier one never reopens it.
  let closedBy: symbol | null = null;
  const pending = new Set<Promise<unknown>>();
  return {
    isClosed: () => closedBy !== null,
    open() {
      closedBy = null;
    },
    check(request: Request) {
      if (closedBy && !isDeletion(request)) throw ApiError.sessionEnded();
    },
    track<T>(work: Promise<T>): Promise<T> {
      pending.add(work);
      const done = () => pending.delete(work);
      work.then(done, done);
      return work;
    },
    async hold() {
      const holder = Symbol('hold');
      const release = () => {
        if (closedBy === holder) closedBy = null;
      };
      closedBy = holder;
      let timer: ReturnType<typeof setTimeout> | undefined;
      const late = new Promise<'late'>((resolve) => {
        timer = setTimeout(() => resolve('late'), HOLD_TIMEOUT_MS);
      });
      const ended = Promise.allSettled([...pending]).then(() => 'ended' as const);
      const result = await Promise.race([ended, late]);
      clearTimeout(timer);
      if (result === 'late') {
        release();
        throw ApiError.network();
      }
      return release;
    },
  };
}
