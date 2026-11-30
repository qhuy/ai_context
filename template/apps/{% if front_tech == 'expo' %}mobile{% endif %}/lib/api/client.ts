import createClient from 'openapi-fetch';

import type { paths } from '@api-client/schema';

import { ApiError } from './errors';
import { within } from './within';

const REQUEST_TIMEOUT_MS = 30_000;

export type ApiClient = ReturnType<typeof createClient<paths>>;

// How a session carries its credentials (rule stack-auth.md): the native session
// adds a bearer token, the web session relies on the HttpOnly cookie and adds the
// CSRF token. Only lib/auth implements it.
export interface AuthTransport {
  readonly credentials: RequestCredentials;
  authorize(request: Request): Promise<Request>;
  // Called once per request on a 401, with the request as it was sent: true when
  // it may be replayed (credentials renewed, by this call or by another request
  // meanwhile), false otherwise.
  renew(sent: Request): Promise<boolean>;
  // Changes at every end of session: nothing of a request is sent, replayed or
  // delivered under a session other than the one that created it.
  generation(): number;
  // Refuses every request but the account deletion until the session ends, and waits
  // for those already sent, so that nothing re-creates the deleted account; the
  // result lets requests through again. Fails if they do not end in time.
  hold(): Promise<() => void>;
  // Declares a request under way, for `hold` to wait for it.
  track<T>(work: Promise<T>): Promise<T>;
  // Resolves once the account of the session is known again (web: after a notice
  // of another tab, the cookie may hold another account). Until then nothing is
  // sent and no answer is delivered: an answer may belong to another account.
  settled?(): Promise<void>;
}

export interface ApiClientOptions {
  baseUrl: string;
  transport: AuthTransport;
  fetch?: (request: Request) => Promise<Response>;
}

// The single HTTP client of the app: the client generated from the contract
// (packages/api-client) with the session transport. A 401 triggers one shared
// renewal, then a single replay; a second 401 is returned to the caller.
export function createApiClient({ baseUrl, transport, fetch: send = (r) => fetch(r) }: ApiClientOptions): ApiClient {
  const exchange = async (input: Request): Promise<Response> => {
    const started = transport.generation();
    const sameSession = () => transport.generation() === started;
    const replay = input.clone();
    // Nothing leaves, and nothing is delivered, while the account is being checked.
    const prepare = async (request: Request) => {
      const ready = await transport.authorize(request);
      await transport.settled?.();
      return ready;
    };
    const receive = async (request: Request) => {
      const response = await sendOnce(send, request);
      await transport.settled?.();
      return response;
    };
    const sent = await prepare(input);
    if (!sameSession()) throw ApiError.sessionEnded();
    const first = await receive(sent);
    // A refused CSRF token means another session in this browser (web): the session
    // is read again, and a request of the previous account is not replayed.
    const csrfRefused = first.status === 403 && (await isCsrfRefusal(first));
    if (first.status !== 401 && !csrfRefused) {
      if (!sameSession()) throw ApiError.sessionEnded();
      return first;
    }
    if (!(await transport.renew(sent))) {
      if (csrfRefused && !sameSession()) throw ApiError.sessionEnded();
      return first;
    }
    const again = await prepare(replay);
    if (!sameSession()) return first;
    const second = await receive(again);
    if (!sameSession()) throw ApiError.sessionEnded();
    return second;
  };
  // The account deletion is the request that `hold` lets through: not waited for.
  // The caller waits a bounded time; `hold` waits for the request itself.
  const authFetch = (input: Request) => {
    const work = isDeletion(input) ? exchange(input) : transport.track(exchange(input));
    return within(work, REQUEST_TIMEOUT_MS, () => ApiError.network());
  };
  return createClient<paths>({ baseUrl, fetch: authFetch, credentials: transport.credentials });
}

async function sendOnce(send: (request: Request) => Promise<Response>, request: Request): Promise<Response> {
  try {
    // Read whole before the session is checked again: nothing of it arrives later.
    const response = await send(request);
    const body = await response.text();
    const { status, statusText, headers } = response;
    return new Response(body === '' ? null : body, { status, statusText, headers });
  } catch {
    throw ApiError.network();
  }
}

async function isCsrfRefusal(response: Response): Promise<boolean> {
  const body: unknown = await response
    .clone()
    .json()
    .catch(() => null);
  return typeof body === 'object' && body !== null && (body as { code?: unknown }).code === 'csrf_failed';
}

export function isDeletion(request: Request): boolean {
  return request.method === 'DELETE' && new URL(request.url).pathname.endsWith('/v1/me');
}

// Result of a generated-client call: the data, or an ApiError built from the
// problem+json body.
export async function unwrap<T>(call: Promise<{ data?: T; error?: unknown; response: Response }>): Promise<T> {
  const { data, error, response } = await call;
  if (!response.ok || error !== undefined) throw await ApiError.fromResponse(response, error);
  return data as T;
}
