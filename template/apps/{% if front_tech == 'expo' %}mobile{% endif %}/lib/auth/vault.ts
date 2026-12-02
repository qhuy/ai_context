import { within } from '@/lib/api/within';
import type { SecureStorage } from '@/lib/storage/secureStore';

import type { Tokens } from './oidc';

const TIMEOUT_MS = 5_000;

// The tokens of the session on the device. One operation at a time, in the order
// asked: the erasure of a session never falls on the tokens of the next one. The
// caller waits a few seconds at most, whatever the keychain does.
export function createVault(storage: SecureStorage, key: string) {
  let queue: Promise<unknown> = Promise.resolve();
  let pending = false;
  const listeners = new Set<() => void>();

  function setPending(value: boolean) {
    if (value === pending) return;
    pending = value;
    for (const listener of listeners) listener();
  }

  function next<T>(operation: () => Promise<T>): Promise<T> {
    const run = queue.then(operation);
    queue = run.catch(() => undefined);
    return within(run, TIMEOUT_MS, () => new Error('the keychain does not answer'));
  }

  return {
    // `unreadable`: something is stored that is not a session.
    read: async (): Promise<Tokens | 'unreadable' | null> => {
      const raw = await next(() => storage.get(key));
      return raw === null ? null : (parse(raw) ?? 'unreadable');
    },
    // Fails when the device refuses or does not answer in time; what it writes after
    // that is removed, so that a refused session leaves nothing behind.
    async write(tokens: Tokens): Promise<void> {
      let refused = false;
      try {
        await next(async () => {
          if (refused) return;
          await storage.set(key, JSON.stringify(tokens));
          if (refused) await storage.remove(key);
          setPending(false);
        });
      } catch (error) {
        refused = true;
        throw error;
      }
    },
    // Never fails: what the device did not erase is told by `erasurePending`. When it
    // refuses to remove, the value is overwritten with nothing.
    async erase(): Promise<void> {
      const erased = next(async () => {
        try {
          await storage.remove(key);
          setPending(false);
        } catch (error) {
          await storage.set(key, '').catch(() => undefined);
          throw error;
        }
      });
      await erased.catch(() => setPending(true));
    },
    erasurePending: () => pending,
    subscribe: (listener: () => void) => {
      listeners.add(listener);
      return () => listeners.delete(listener);
    },
  };
}

function parse(raw: string): Tokens | null {
  try {
    const value: unknown = JSON.parse(raw);
    if (typeof value !== 'object' || value === null) return null;
    const { accessToken, refreshToken, expiresAt } = value as Record<string, unknown>;
    if (typeof accessToken !== 'string' || typeof refreshToken !== 'string' || typeof expiresAt !== 'number') {
      return null;
    }
    return { accessToken, refreshToken, expiresAt };
  } catch {
    return null;
  }
}
