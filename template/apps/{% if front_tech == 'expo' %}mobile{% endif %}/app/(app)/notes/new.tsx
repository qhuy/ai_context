import { useRouter } from 'expo-router';

import { NoteEditor } from '@/features/notes/components/NoteEditor';
import { Screen } from '@/ui/partials/Screen';

export default function NewNoteRoute() {
  const router = useRouter();
  return (
    <Screen>
      <NoteEditor onDone={() => router.back()} />
    </Screen>
  );
}
