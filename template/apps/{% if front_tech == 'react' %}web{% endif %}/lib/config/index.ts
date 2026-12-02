import { z } from 'zod';

// Public configuration of the web app (AUT-8): the address of the back, embedded at
// build time from PUBLIC_BASE_URL by next.config.ts, readable by anyone; it never
// holds a secret. The identity provider belongs to the back: changing it changes
// nothing here.
// TLS (ASVS V9.1.1, rule stack-auth.md): https, except towards this very machine.
const LOOPBACK = /^(localhost|127\.\d+\.\d+\.\d+|\[::1\])$/;

export function allowsAddress(value: string): boolean {
  try {
    const { protocol, hostname } = new URL(value);
    return protocol === 'https:' || (protocol === 'http:' && LOOPBACK.test(hostname));
  } catch {
    return false;
  }
}

const configSchema = z.object({
  apiUrl: z
    .url({ protocol: /^https?$/ })
    .refine(allowsAddress, { message: 'https is required' })
    .transform((url) => url.replace(/\/+$/, '')),
});

export type AppConfig = z.infer<typeof configSchema>;

export class ConfigError extends Error {
  override name = 'ConfigError';
}

export function parseAppConfig(raw: unknown): AppConfig {
  const result = configSchema.safeParse(raw);
  if (!result.success) {
    const fields = result.error.issues.map((issue) => issue.path.join('.')).join(', ');
    throw new ConfigError(`invalid app configuration (PUBLIC_BASE_URL): ${fields}`);
  }
  return result.data;
}

// Read once by app/providers.tsx; the static export builds every page with it, so a
// wrong value stops `make build`.
export function readAppConfig(): AppConfig {
  return parseAppConfig({ apiUrl: process.env.APP_API_URL });
}
