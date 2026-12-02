import { createApiClient, unwrap, type AuthTransport } from './client';
import { ApiError } from './errors';

const transport: AuthTransport = {
  credentials: 'omit',
  authorize: async (r) => r,
  renew: jest.fn(async () => false),
  hold: async () => () => undefined,
  track: (work) => work,
  generation: () => 0,
};

function answer(status: number, body?: unknown, headers: Record<string, string> = {}) {
  return jest.fn(
    async () =>
      new Response(body === undefined ? null : JSON.stringify(body), {
        status,
        headers: { 'Content-Type': 'application/problem+json', ...headers },
      }),
  );
}

describe('API client', () => {
  it('turns a problem+json answer into an ApiError with its code and request id', async () => {
    const api = createApiClient({
      baseUrl: 'https://api.test',
      transport,
      fetch: answer(
        422,
        {
          type: 'about:blank',
          title: 'x',
          status: 422,
          code: 'validation_failed',
          errors: [{ field: 'title', message: 'too long' }],
        },
        { 'X-Request-Id': 'r-1' },
      ),
    });
    const error = await unwrap(api.GET('/v1/me')).catch((e: unknown) => e);
    expect(error).toBeInstanceOf(ApiError);
    expect(error).toMatchObject({
      status: 422,
      code: 'validation_failed',
      requestId: 'r-1',
      fields: { title: 'invalid' },
    });
  });

  it.each([
    [401, 'unauthenticated'],
    [403, 'forbidden'],
    [404, 'not_found'],
    [429, 'rate_limited'],
    [503, 'unavailable'],
    [400, 'bad_request'],
    [500, 'internal_error'],
  ])('maps %i without a known code to %s', async (status, code) => {
    const api = createApiClient({ baseUrl: 'https://api.test', transport, fetch: answer(status, { code: 'other' }) });
    await expect(unwrap(api.GET('/v1/me'))).rejects.toMatchObject({ code });
  });

  it('does not renew on a 403 and returns it as an access refusal', async () => {
    const renew = jest.fn(async () => true);
    const api = createApiClient({
      baseUrl: 'https://api.test',
      transport: { ...transport, renew },
      fetch: answer(403, { code: 'forbidden' }),
    });
    await expect(unwrap(api.GET('/v1/me'))).rejects.toMatchObject({ code: 'forbidden' });
    expect(renew).not.toHaveBeenCalled();
  });

  it('replays once after a renewal, then gives the second 401 back', async () => {
    const send = answer(401, { code: 'unauthenticated' });
    const api = createApiClient({
      baseUrl: 'https://api.test',
      transport: { ...transport, renew: async () => true },
      fetch: send,
    });
    await expect(unwrap(api.GET('/v1/me'))).rejects.toMatchObject({ code: 'unauthenticated' });
    expect(send).toHaveBeenCalledTimes(2);
  });

  it('reports a network failure with its own code', async () => {
    const api = createApiClient({
      baseUrl: 'https://api.test',
      transport,
      fetch: jest.fn(async () => {
        throw new TypeError('Network request failed');
      }),
    });
    await expect(unwrap(api.GET('/v1/me'))).rejects.toMatchObject({ code: 'network_error', status: 0 });
  });

  it('reads a body that is not JSON as an unknown error', async () => {
    const api = createApiClient({
      baseUrl: 'https://api.test',
      transport,
      fetch: jest.fn(async () => new Response('<html>', { status: 502 })),
    });
    await expect(unwrap(api.GET('/v1/me'))).rejects.toMatchObject({ code: 'internal_error' });
  });
});
