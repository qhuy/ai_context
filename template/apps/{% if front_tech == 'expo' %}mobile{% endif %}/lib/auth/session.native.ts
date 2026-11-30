import type { AuthTransport } from '@/lib/api/client';
import { within } from '@/lib/api/within';
import type { AppConfig } from '@/lib/config';
import { createSystemAuthBrowser, type AuthBrowser } from '@/lib/native/authBrowser';
import { randomToken } from '@/lib/native/random';
import { createSecureStorage, type SecureStorage } from '@/lib/storage/secureStore';

import { discover, exchangeCode, isRefused, refresh, revoke, type Endpoints, type Tokens } from './oidc';
import { createGate, createStatus, SignInError, type Session } from './types';
import { createVault } from './vault';

// iOS and Android session (AUT-5): Authorization Code + PKCE in the system browser,
// tokens in the secure storage only, one shared refresh at a time.
//
// Three rules hold it together. The end of a session is local and immediate: nothing
// is waited for before the user is signed out. A result belongs to the session that
// asked for it (`generation`): late, it is revoked, never kept. No wait is unbounded.
export const STORAGE_KEY = 'auth.tokens';
const REFRESH_MARGIN_MS = 30_000;
const PROVIDER_TIMEOUT_MS = 15_000;
const REVOCATION_TIMEOUT_MS = 5_000;

export interface NativeSessionDeps {
  config: AppConfig;
  browser?: AuthBrowser;
  storage?: SecureStorage;
  nonce?: () => string;
  now?: () => number;
}

export function redirectUri(config: AppConfig): string {
  return `${config.redirectScheme}://auth/callback`;
}

export function createSession({
  config,
  browser = createSystemAuthBrowser(),
  storage = createSecureStorage(),
  nonce = () => randomToken(),
  now = Date.now,
}: NativeSessionDeps): Session {
  const status = createStatus('restoring');
  const gate = createGate();
  const vault = createVault(storage, STORAGE_KEY);
  const late = () => new SignInError('timeout');
  let tokens: Tokens | null = null;
  let generation = 0;
  let refreshing: Promise<boolean> | null = null;
  let endpoints: Endpoints | null = null;

  async function getEndpoints(): Promise<Endpoints> {
    endpoints ??= await within(discover(config.oidcIssuer, config.allowsAddress), PROVIDER_TIMEOUT_MS, late);
    return endpoints;
  }

  // Best effort: a token that cannot be revoked expires at the provider
  // (docs/security-baseline.md, MASVS-AUTH-1).
  async function revokeQuietly(refreshToken: string): Promise<void> {
    try {
      await revoke(await getEndpoints(), config.oidcClientId, refreshToken);
    } catch {
      // Unreachable provider.
    }
  }

  // Ends the session here and now; returns what is left to revoke.
  function close(): Tokens | null {
    const ended = tokens;
    generation += 1;
    tokens = null;
    refreshing = null;
    gate.open();
    status.set('signed-out');
    return ended;
  }

  // true: new tokens. false: refresh refused or not rotated (signed out and erased),
  // session ended meanwhile, or provider unreachable or failing (session kept: the
  // screen offers to try again). Rule stack-auth.md, « Obligations du front ».
  async function refreshTokens(current: Tokens): Promise<boolean> {
    const started = generation;
    const same = () => started === generation;
    try {
      const next = await refresh(await getEndpoints(), config.oidcClientId, current.refreshToken, now);
      if (!same()) {
        await revokeQuietly(next.refreshToken);
        return false;
      }
      // In memory first: the provider has already consumed the previous tokens, which
      // the device must not keep either.
      tokens = next;
      await vault.write(next).catch(() => (same() ? vault.erase() : undefined));
      return same();
    } catch (error) {
      if (isRefused(error) && same()) {
        close();
        await vault.erase();
      }
      return false;
    }
  }

  // One refresh at a time, shared. A caller stops waiting after a while; the refresh
  // goes on, and the next caller shares it.
  async function refreshOnce(): Promise<boolean> {
    if (!tokens) return false;
    if (!refreshing) {
      const run = refreshTokens(tokens).finally(() => {
        if (refreshing === run) refreshing = null;
      });
      refreshing = run;
    }
    return within(refreshing, PROVIDER_TIMEOUT_MS, late).catch(() => false);
  }

  const transport: AuthTransport = {
    credentials: 'omit',
    async authorize(request) {
      gate.check(request);
      if (tokens && tokens.expiresAt - REFRESH_MARGIN_MS <= now()) await refreshOnce();
      if (tokens) request.headers.set('Authorization', `Bearer ${tokens.accessToken}`);
      return request;
    },
    async renew(sent) {
      if (!tokens) return false;
      // Another request refreshed while this one was on its way: replay, no new refresh.
      if (sent.headers.get('Authorization') !== `Bearer ${tokens.accessToken}`) return true;
      return refreshOnce();
    },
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
        const stored = await vault.read();
        tokens = stored === 'unreadable' ? null : stored;
        if (stored === 'unreadable') await vault.erase();
      } catch {
        // Unreadable keychain: the user signs in again.
        tokens = null;
      }
      status.set(tokens ? 'signed-in' : 'signed-out');
    },
    async signIn() {
      const found = await getEndpoints();
      const expected = nonce();
      const uri = redirectUri(config);
      const result = await browser.authorize({
        authorizationEndpoint: found.authorizationEndpoint,
        clientId: config.oidcClientId,
        redirectUri: uri,
        scopes: ['openid'],
        nonce: expected,
      });
      if (result.type === 'cancel') return 'cancelled';
      if (result.type === 'error') throw new SignInError(result.error);
      const exchange = exchangeCode(found, {
        issuer: config.oidcIssuer,
        clientId: config.oidcClientId,
        redirectUri: uri,
        code: result.code,
        codeVerifier: result.codeVerifier,
        nonce: expected,
        now,
      });
      const next = await within(exchange, PROVIDER_TIMEOUT_MS, late).catch((error: unknown) => {
        void exchange.then(
          (tooLate) => revokeQuietly(tooLate.refreshToken),
          () => undefined,
        );
        throw error;
      });
      try {
        await vault.write(next);
      } catch {
        await within(revokeQuietly(next.refreshToken), REVOCATION_TIMEOUT_MS, late).catch(() => undefined);
        throw new SignInError('storage');
      }
      generation += 1;
      tokens = next;
      status.set('signed-in');
      return 'signed-in';
    },
    purgePending: vault.erasurePending,
    subscribePurge: vault.subscribe,
    async retryPurge() {
      if (!tokens) await vault.erase();
      return !vault.erasurePending();
    },
    // Signed out first, whatever the device and the provider do; then both are asked.
    async signOut() {
      const ended = close();
      const erased = vault.erase();
      if (ended) {
        const revoked = revokeQuietly(ended.refreshToken);
        await within(revoked, REVOCATION_TIMEOUT_MS, late).catch(() => undefined);
      }
      await erased;
    },
  };
}
