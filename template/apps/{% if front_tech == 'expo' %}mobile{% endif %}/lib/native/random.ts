import * as Crypto from 'expo-crypto';

// Random value for the OpenID Connect `nonce` (cryptographically secure source).
export function randomToken(bytes = 32): string {
  const values = Crypto.getRandomBytes(bytes);
  return Array.from(values, (b) => b.toString(16).padStart(2, '0')).join('');
}
