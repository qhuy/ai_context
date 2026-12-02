import type { components } from '@api-client/schema';

export type ErrorCode = components['schemas']['ErrorCode'];
export type Problem = components['schemas']['Problem'];

const KNOWN_CODES: ReadonlySet<string> = new Set<ErrorCode>([
  'bad_request',
  'invalid_cursor',
  'unauthenticated',
  'forbidden',
  'csrf_failed',
  'not_found',
  'method_not_allowed',
  'payload_too_large',
  'unsupported_media_type',
  'validation_failed',
  'rate_limited',
  'internal_error',
  'unavailable',
]);

// Error of an API call, built from the application/problem+json body of the
// contract (RFC 9457). Screens translate `code`; `requestId` helps support.
export class ApiError extends Error {
  override name = 'ApiError';

  constructor(
    readonly status: number,
    readonly code: ErrorCode | 'network_error',
    readonly requestId: string | undefined,
    readonly fields: Readonly<Record<string, string>> = {},
  ) {
    super(`API error ${status} ${code}`);
  }

  static async fromResponse(response: Response, body?: unknown): Promise<ApiError> {
    const requestId = response.headers.get('X-Request-Id') ?? undefined;
    const problem =
      body ??
      (await response
        .clone()
        .json()
        .catch(() => undefined));
    const code = readCode(problem) ?? fallbackCode(response.status);
    return new ApiError(response.status, code, requestId, readFields(problem));
  }

  static sessionEnded(): ApiError {
    return new ApiError(401, 'unauthenticated', undefined);
  }

  static network(): ApiError {
    return new ApiError(0, 'network_error', undefined);
  }
}

function readCode(problem: unknown): ErrorCode | undefined {
  if (typeof problem !== 'object' || problem === null) return undefined;
  const code = (problem as { code?: unknown }).code;
  return typeof code === 'string' && KNOWN_CODES.has(code) ? (code as ErrorCode) : undefined;
}

function readFields(problem: unknown): Record<string, string> {
  if (typeof problem !== 'object' || problem === null) return {};
  const errors = (problem as { errors?: unknown }).errors;
  if (!Array.isArray(errors)) return {};
  const fields: Record<string, string> = {};
  for (const item of errors) {
    if (typeof item === 'object' && item !== null) {
      const { field } = item as { field?: unknown };
      // The server message is in English: screens show their own text per field.
      if (typeof field === 'string') fields[field] = 'invalid';
    }
  }
  return fields;
}

function fallbackCode(status: number): ErrorCode {
  if (status === 401) return 'unauthenticated';
  if (status === 403) return 'forbidden';
  if (status === 404) return 'not_found';
  if (status === 429) return 'rate_limited';
  if (status === 503) return 'unavailable';
  if (status >= 400 && status < 500) return 'bad_request';
  return 'internal_error';
}
