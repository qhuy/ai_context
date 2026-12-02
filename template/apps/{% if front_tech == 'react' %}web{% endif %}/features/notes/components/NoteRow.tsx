import Link from 'next/link';
import { memo } from 'react';

import { Button } from '@/ui/primitives/button';

import type { Note } from '../api';

export interface NoteRowProps {
  note: Note;
  href: string;
}

// One line of the list: a link to the note, named by its visible text (WCAG 2.5.3).
export const NoteRow = memo(function NoteRow({ note, href }: NoteRowProps) {
  return (
    <Button
      asChild
      variant="ghost"
      className="h-auto w-full flex-col items-start justify-center gap-0 rounded-none border-b border-border px-4 py-3 text-left whitespace-normal"
    >
      <Link href={href}>
        <span className="line-clamp-1 font-medium">{note.title}</span>
        {/* The space keeps the title and the body apart in the name read by screen readers. */}
        {note.body ? (
          <>
            {' '}
            <span className="line-clamp-2 text-sm text-muted-foreground">{note.body}</span>
          </>
        ) : null}
      </Link>
    </Button>
  );
});
