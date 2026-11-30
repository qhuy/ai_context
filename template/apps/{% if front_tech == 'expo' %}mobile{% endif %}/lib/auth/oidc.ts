import {
  exchangeCodeAsync,
  fetchDiscoveryAsync,
  refreshAsync,
  revokeAsync,
  TokenError,
  TokenTypeHint,
} from 'expo-auth-session';

import { SignInError } from './types';

export interface Endpoints {
  authorizationEndpoint: string;
  tokenEndpoint: string;
  revocationEndpoint: string;
}

export interface Tokens {
  accessToken: string;
  refreshToken: string;
  // Milliseconds since the epoch.
  expiresAt: number;
}

// Discovery document of the provider (OpenID Connect Discovery § 4): read at the
// issuer without its trailing slash; the issuer it declares must be exactly the
// configured one, trailing slash included.
export async function discover(
  issuer: string,
  allowsAddress: (url: string) => boolean = () => true,
): Promise<Endpoints> {
  const discovery = await fetchDiscoveryAsync(issuer.replace(/\/+$/, ''));
  if (discovery.discoveryDocument?.issuer !== issuer) throw new SignInError('issuer_mismatch');
  if (!discovery.authorizationEndpoint || !discovery.tokenEndpoint) throw new SignInError('discovery_incomplete');
  // Sign-out revokes (stack-auth.md): a provider that cannot is refused at once.
  if (!discovery.revocationEndpoint) throw new SignInError('revocation_unsupported');
  // Codes and tokens travel to these addresses: https, as the configuration (MASVS-NETWORK-1).
  const announced = [discovery.authorizationEndpoint, discovery.tokenEndpoint, discovery.revocationEndpoint];
  if (!announced.every(allowsAddress)) throw new SignInError('insecure_endpoint');
  return {
    authorizationEndpoint: discovery.authorizationEndpoint,
    tokenEndpoint: discovery.tokenEndpoint,
    revocationEndpoint: discovery.revocationEndpoint,
  };
}

export interface CodeExchange {
  issuer: string;
  clientId: string;
  redirectUri: string;
  code: string;
  codeVerifier: string;
  nonce: string;
  now: () => number;
}

export async function exchangeCode(endpoints: Endpoints, x: CodeExchange): Promise<Tokens> {
  const response = await exchangeCodeAsync(
    { clientId: x.clientId, code: x.code, redirectUri: x.redirectUri, extraParams: { code_verifier: x.codeVerifier } },
    { tokenEndpoint: endpoints.tokenEndpoint },
  );
  if (!response.idToken) throw new SignInError('id_token_missing');
  checkIdToken(response.idToken, x);
  return toTokens(response, x.now);
}

export async function refresh(
  endpoints: Endpoints,
  clientId: string,
  refreshToken: string,
  now: () => number,
): Promise<Tokens> {
  const response = await refreshAsync({ clientId, refreshToken }, { tokenEndpoint: endpoints.tokenEndpoint });
  // Rotation is mandatory (stack-auth.md): a new refresh token at every use.
  if (!response.refreshToken || response.refreshToken === refreshToken) throw new SignInError('refresh_not_rotated');
  return toTokens(response, now);
}

// The provider refused the refresh token itself (RFC 6749 § 5.2) or does not
// rotate it; a network or server failure is not a refusal.
export function isRefused(error: unknown): boolean {
  if (error instanceof SignInError) return error.reason === 'refresh_not_rotated';
  return error instanceof TokenError && ['invalid_grant', 'invalid_client', 'unauthorized_client'].includes(error.code);
}

export async function revoke(endpoints: Endpoints, clientId: string, refreshToken: string): Promise<void> {
  await revokeAsync(
    { clientId, token: refreshToken, tokenTypeHint: TokenTypeHint.RefreshToken },
    { revocationEndpoint: endpoints.revocationEndpoint },
  );
}

function toTokens(
  response: { accessToken: string; refreshToken?: string; expiresIn?: number },
  now: () => number,
): Tokens {
  if (!response.refreshToken) throw new SignInError('refresh_token_missing');
  return {
    accessToken: response.accessToken,
    refreshToken: response.refreshToken,
    expiresAt: now() + (response.expiresIn ?? 60) * 1000,
  };
}

// ID token received straight from the token endpoint over TLS (OpenID Connect
// Core § 3.1.3.7): issuer, audience, expiry and nonce are checked; the back checks
// the signature of every access token it receives.
function checkIdToken(idToken: string, x: CodeExchange) {
  const claims = decodePayload(idToken);
  const audience = Array.isArray(claims.aud) ? claims.aud : [claims.aud];
  if (claims.iss !== x.issuer) throw new SignInError('id_token_issuer');
  if (!audience.includes(x.clientId)) throw new SignInError('id_token_audience');
  if (typeof claims.exp !== 'number' || claims.exp * 1000 <= x.now()) throw new SignInError('id_token_expired');
  if (claims.nonce !== x.nonce) throw new SignInError('id_token_nonce');
}

function decodePayload(jwt: string): Record<string, unknown> {
  const part = jwt.split('.')[1];
  if (!part) throw new SignInError('id_token_malformed');
  try {
    const base64 = part.replace(/-/g, '+').replace(/_/g, '/');
    const json = atob(base64.padEnd(base64.length + ((4 - (base64.length % 4)) % 4), '='));
    const claims: unknown = JSON.parse(json);
    if (typeof claims !== 'object' || claims === null) throw new Error('not an object');
    return claims as Record<string, unknown>;
  } catch {
    throw new SignInError('id_token_malformed');
  }
}
