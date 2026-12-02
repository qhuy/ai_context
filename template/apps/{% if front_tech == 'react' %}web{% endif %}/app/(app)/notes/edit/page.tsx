'use client';

import { useRouter, useSearchParams } from 'next/navigation';
import { Suspense } from 'react';

import { NoteEditor } from '@/features/notes/components/NoteEditor';

// The note is named in the address (?id=): a static export has no page per note.
function Editor() {
  const router = useRouter();
  const id = useSearchParams().get('id');
  return <NoteEditor id={id} onDone={() => router.push('/')} />;
}

export default function EditNotePage() {
  return (
    <Suspense>
      <Editor />
    </Suspense>
  );
}
