import type { components } from '@api-client/schema';
import { unwrap, type ApiClient } from '@/lib/api/client';

export type Me = components['schemas']['User'];

export function getMe(api: ApiClient): Promise<Me> {
  return unwrap(api.GET('/v1/me'));
}

// Account deletion (PRV-1, stores): the back deletes the account and its data.
export async function deleteMe(api: ApiClient): Promise<void> {
  await unwrap(api.DELETE('/v1/me'));
}
