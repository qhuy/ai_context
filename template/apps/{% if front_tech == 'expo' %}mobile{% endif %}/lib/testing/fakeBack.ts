import type { components } from '@api-client/schema';

type User = components['schemas']['User'];
// Entry of a collection, as the example has them: the fake back belongs to no
// feature, it serves any /v1/<collection> of the contract.
export interface Item {
  id: string;
  title: string;
  body: string;
  createdAt: string;
  updatedAt: string;
}

// In-memory back that answers like the contract (apps/api/openapi.yaml) for the
// routes of the app; tests call `fail` to make a route answer an error.
export interface FakeBack {
  fetch: (input: Request) => Promise<Response>;
  items(collection: string): Item[];
  me: User | null;
  calls: { method: string; path: string; headers: Headers }[];
  fail(method: string, path: string, status: number, code: string, times?: number): void;
  delay(ms: number): void;
  // Awaited before each answer: lets a test order the requests.
  onRequest: (request: Request) => Promise<void>;
}

export function problem(status: number, code: string, requestId = 'req-test'): Response {
  return new Response(JSON.stringify({ type: 'about:blank', title: code, status, code }), {
    status,
    headers: { 'Content-Type': 'application/problem+json', 'X-Request-Id': requestId },
  });
}

function json(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), { status, headers: { 'Content-Type': 'application/json' } });
}

export function createFakeBack(seed: { collections?: Record<string, Item[]>; me?: User | null } = {}): FakeBack {
  const failures: { method: string; path: string; status: number; code: string; times: number }[] = [];
  let latency = 0;
  let counter = 0;
  const collections = new Map<string, Item[]>(Object.entries(seed.collections ?? {}));
  const items = (name: string) => collections.get(name) ?? [];
  const back: FakeBack = {
    items,
    me:
      seed.me === undefined
        ? {
            id: '00000000-0000-4000-8000-000000000001',
            issuer: 'http://localhost:8080/realms/app',
            subject: 'alice-sub',
            roles: ['user'],
            createdAt: '2026-01-02T03:04:05Z',
          }
        : seed.me,
    calls: [],
    onRequest: async () => undefined,
    fail(method, path, status, code, times = Infinity) {
      failures.push({ method, path, status, code, times });
    },
    delay(ms) {
      latency = ms;
    },
    async fetch(request) {
      const url = new URL(request.url);
      const path = url.pathname;
      back.calls.push({ method: request.method, path, headers: request.headers });
      await back.onRequest(request);
      if (latency) await new Promise((resolve) => setTimeout(resolve, latency));
      const failure = failures.find((f) => f.method === request.method && f.path === path && f.times > 0);
      if (failure) {
        failure.times -= 1;
        return problem(failure.status, failure.code);
      }
      if (path === '/v1/me' && request.method === 'GET') return back.me ? json(back.me) : problem(404, 'not_found');
      if (path === '/v1/me' && request.method === 'DELETE') {
        back.me = null;
        collections.clear();
        return new Response(null, { status: 204 });
      }
      const [, name = '', id] = /^\/v1\/([a-z]+)(?:\/([^/]+))?$/.exec(path) ?? [];
      if (name && !id && request.method === 'GET') {
        const limit = Number(url.searchParams.get('limit') ?? 20);
        const start = Number(url.searchParams.get('cursor') ?? 0);
        const all = items(name);
        const next = start + limit < all.length ? String(start + limit) : null;
        return json({ items: all.slice(start, start + limit), nextCursor: next });
      }
      if (name && !id && request.method === 'POST') {
        const body = (await request.json()) as { title: string; body?: string };
        counter += 1;
        const now = new Date(Date.UTC(2026, 0, 1, 0, 0, counter)).toISOString();
        const created: Item = {
          id: `00000000-0000-4000-8000-${String(counter).padStart(12, '0')}`,
          title: body.title,
          body: body.body ?? '',
          createdAt: now,
          updatedAt: now,
        };
        collections.set(name, [created, ...items(name)]);
        return json(created, 201);
      }
      if (name && id) {
        const current = items(name).find((item) => item.id === id);
        if (!current) return problem(404, 'not_found');
        if (request.method === 'GET') return json(current);
        if (request.method === 'PATCH') {
          const patch = (await request.json()) as Partial<Item>;
          const updated = { ...current, ...patch, updatedAt: new Date(Date.UTC(2026, 1, 1)).toISOString() };
          collections.set(
            name,
            items(name).map((item) => (item.id === id ? updated : item)),
          );
          return json(updated);
        }
        if (request.method === 'DELETE') {
          collections.set(
            name,
            items(name).filter((item) => item.id !== id),
          );
          return new Response(null, { status: 204 });
        }
      }
      return problem(404, 'not_found');
    },
  };
  return back;
}

export function makeItems(count: number, label: string): Item[] {
  return Array.from({ length: count }, (_, i) => ({
    id: `10000000-0000-4000-8000-${String(i + 1).padStart(12, '0')}`,
    title: `${label} ${i + 1}`,
    body: i % 2 ? `Body ${i + 1}` : '',
    createdAt: '2026-01-01T00:00:00Z',
    updatedAt: '2026-01-01T00:00:00Z',
  }));
}
