import type { components } from '@api-client/schema';
import { unwrap, type ApiClient } from '@/lib/api/client';

import type { NoteInput } from './noteSchema';

export type Note = components['schemas']['Note'];
export type NotePage = components['schemas']['NotePage'];

export const PAGE_SIZE = 20;

export function listNotes(api: ApiClient, cursor?: string): Promise<NotePage> {
  return unwrap(api.GET('/v1/notes', { params: { query: { limit: PAGE_SIZE, ...(cursor ? { cursor } : {}) } } }));
}

export function getNote(api: ApiClient, id: string): Promise<Note> {
  return unwrap(api.GET('/v1/notes/{id}', { params: { path: { id } } }));
}

export function createNote(api: ApiClient, input: NoteInput): Promise<Note> {
  return unwrap(api.POST('/v1/notes', { body: input }));
}

export function updateNote(api: ApiClient, id: string, input: NoteInput): Promise<Note> {
  return unwrap(api.PATCH('/v1/notes/{id}', { params: { path: { id } }, body: input }));
}

export async function deleteNote(api: ApiClient, id: string): Promise<void> {
  await unwrap(api.DELETE('/v1/notes/{id}', { params: { path: { id } } }));
}
