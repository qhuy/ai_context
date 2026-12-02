import { ApiError } from '@/lib/api/errors';

import { createI18n } from '.';
import { describeError } from './errors';

describe('error messages (ASVS V7.4.1)', () => {
  const t = createI18n({}, 'en').t;

  it('describes a refused request by its code and request id, never by the server detail', async () => {
    const response = new Response(
      JSON.stringify({ code: 'validation_failed', detail: 'pq: relation "notes" violates constraint' }),
      { status: 422, headers: { 'Content-Type': 'application/problem+json', 'X-Request-Id': 'req-42' } },
    );
    const described = describeError(t, await ApiError.fromResponse(response));
    expect(described).toEqual({ message: 'Some fields are not valid.', detail: 'Support reference: req-42' });
    expect(JSON.stringify(described)).not.toContain('pq:');
  });

  it('gives a generic message for anything that is not an error of the API', () => {
    expect(describeError(t, new Error('stack trace'))).toEqual({ message: 'Something went wrong. Try again later.' });
  });

  it('has a text for every error code of the contract, in both languages', () => {
    const fr = createI18n({}, 'fr').t;
    for (const code of [
      'bad_request',
      'forbidden',
      'csrf_failed',
      'rate_limited',
      'unavailable',
      'network_error',
    ] as const) {
      const error = new ApiError(400, code, undefined);
      expect(describeError(t, error).message).not.toMatch(/^errors\./);
      expect(describeError(fr, error).message).not.toBe(describeError(t, error).message);
    }
  });
});
