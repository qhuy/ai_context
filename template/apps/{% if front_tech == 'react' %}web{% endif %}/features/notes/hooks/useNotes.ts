import { useInfiniteQuery, useMutation, useQuery, useQueryClient } from '@tanstack/react-query';

import { useApi } from '@/lib/api/context';

import { createNote, deleteNote, getNote, listNotes, updateNote, type Note } from '../api';
import type { NoteInput } from '../noteSchema';

// Query keys (rule tech-react.md): [absolute HTTP path, JSON parameters].
export const notesKey = ['/v1/notes'] as const;
const noteKey = (id: string | undefined) => ['/v1/notes/{id}', { id }] as const;

// Paginated list (cursor of the contract): one page at a time, kept in the cache.
export function useNotes() {
  const api = useApi();
  return useInfiniteQuery({
    queryKey: notesKey,
    queryFn: ({ pageParam }) => listNotes(api, pageParam),
    initialPageParam: undefined as string | undefined,
    getNextPageParam: (page) => page.nextCursor ?? undefined,
    select: (data) => data.pages.flatMap((page) => page.items),
  });
}

export function useNote(id: string | undefined) {
  const api = useApi();
  return useQuery({
    queryKey: noteKey(id),
    queryFn: () => getNote(api, id as string),
    enabled: id !== undefined,
  });
}

export function useSaveNote(id: string | undefined) {
  const api = useApi();
  const queryClient = useQueryClient();
  return useMutation({
    mutationFn: (input: NoteInput): Promise<Note> => (id ? updateNote(api, id, input) : createNote(api, input)),
    onSuccess: async (note) => {
      queryClient.setQueryData(noteKey(note.id), note);
      await queryClient.invalidateQueries({ queryKey: notesKey, exact: true });
    },
  });
}

export function useDeleteNote() {
  const api = useApi();
  const queryClient = useQueryClient();
  return useMutation({
    mutationFn: (id: string) => deleteNote(api, id),
    onSuccess: async (_, id) => {
      queryClient.removeQueries({ queryKey: noteKey(id) });
      await queryClient.invalidateQueries({ queryKey: notesKey, exact: true });
    },
  });
}
