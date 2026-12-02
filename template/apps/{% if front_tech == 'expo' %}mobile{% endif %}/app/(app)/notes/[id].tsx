import { useLocalSearchParams, useRouter } from 'expo-router';

import { NoteEditor } from '@/features/notes/components/NoteEditor';
import { Screen } from '@/ui/partials/Screen';

export default function EditNoteRoute() {
  const router = useRouter();
  const { id } = useLocalSearchParams<{ id: string }>();
  return (
    <Screen>
      <NoteEditor id={id ?? ''} onDone={() => router.back()} />
    </Screen>
  );
}
