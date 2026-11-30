import Constants from 'expo-constants';
import { z } from 'zod';

// Public configuration of the app (AUT-8): written by app.config.ts from the
// environment at build time, embedded in the app, readable by anyone. It never
// holds a secret. Changing the identity provider only changes these values.
// Plain http (MASVS-NETWORK-1, stack-auth.md): in development only, towards this
// machine, an emulator or the local network. A local build outside development (web
// scenario, `make build` without EAS) may still talk to this very machine; any other
// distributed build requires https.
const LOOPBACK = /^(localhost|127\.\d+\.\d+\.\d+|\[::1\])$/;
const LOCAL_NETWORK = /^(10\.\d+\.\d+\.\d+|192\.168\.\d+\.\d+|172\.(1[6-9]|2\d|3[01])\.\d+\.\d+)$/;

function isAllowed(value: string, development: boolean, environment: string): boolean {
  if (value.startsWith('https://')) return true;
  try {
    const { hostname } = new URL(value);
    if (LOOPBACK.test(hostname)) return development || environment === 'local';
    return development && LOCAL_NETWORK.test(hostname);
  } catch {
    return false;
  }
}

function configSchema(development: boolean, environment: string) {
  const address = z
    .url({ protocol: /^https?$/ })
    .refine((value) => isAllowed(value, development, environment), { message: 'https is required' });
  return z.object({
    apiUrl: address.transform((url) => url.replace(/\/+$/, '')),
    oidcIssuer: address,
    oidcClientId: z.string().min(1),
    redirectScheme: z.string().regex(/^[a-z][a-z0-9+.-]*$/),
  });
}

// The parsed values, and the address rule they were checked with: the addresses
// announced later by the identity provider follow the same rule.
export type AppConfig = z.infer<ReturnType<typeof configSchema>> & { allowsAddress(url: string): boolean };

export class ConfigError extends Error {
  override name = 'ConfigError';
}

export function parseAppConfig(extra: unknown, { development = __DEV__ } = {}): AppConfig {
  const environment = (extra as { environment?: unknown } | undefined)?.environment ?? 'local';
  const result = configSchema(development, String(environment)).safeParse(extra);
  if (!result.success) {
    const fields = result.error.issues.map((issue) => issue.path.join('.')).join(', ');
    throw new ConfigError(`invalid app configuration (app.config.ts, extra): ${fields}`);
  }
  return { ...result.data, allowsAddress: (url: string) => isAllowed(url, development, String(environment)) };
}

export function readAppConfig(): AppConfig {
  return parseAppConfig(Constants.expoConfig?.extra);
}
