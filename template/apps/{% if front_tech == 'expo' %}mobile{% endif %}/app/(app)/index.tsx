// example:begin
import { useRouter } from 'expo-router';
import { useCallback } from 'react';

import { NoteList } from '@/features/notes/components/NoteList';
// example:end
import { Screen } from '@/ui/partials/Screen';

// Home of the signed-in zone. `make remove-example` keeps this route and its
// frame: the first feature of the project takes the place of the notes.
export default function HomeRoute() {
  // example:begin
  const router = useRouter();
  const open = useCallback((id: string) => router.push({ pathname: '/notes/[id]', params: { id } }), [router]);
  const create = useCallback(() => router.push('/notes/new'), [router]);
  // example:end
  return (
    <Screen>
      {/* example:begin */}
      <NoteList onOpen={open} onCreate={create} />
      {/* example:end */}
    </Screen>
  );
}
