'use client';

import { useRouter } from 'next/navigation';

import { NoteEditor } from '@/features/notes/components/NoteEditor';

export default function NewNotePage() {
  const router = useRouter();
  return <NoteEditor onDone={() => router.push('/')} />;
}
