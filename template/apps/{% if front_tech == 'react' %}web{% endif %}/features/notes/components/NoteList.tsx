'use client';

import { useVirtualizer } from '@tanstack/react-virtual';
import Link from 'next/link';
import { useRef } from 'react';
import { useTranslation } from 'react-i18next';

import { describeError } from '@/lib/i18n/errors';
import { AsyncContent } from '@/ui/partials/AsyncContent';
import { Alert, AlertDescription, AlertTitle } from '@/ui/primitives/alert';
import { Button } from '@/ui/primitives/button';

import { useNotes } from '../hooks/useNotes';
import { NoteRow } from './NoteRow';

export interface NoteListProps {
  // Address of the editor page; the note goes in its query (?id=).
  editHref: string;
  newHref: string;
}

// Estimated height of a row before it is measured, in pixels.
const ROW_HEIGHT = 64;

// Notes of the signed-in user: virtualised list (only the rows near the screen are
// in the page, PRF-4), one page of the contract loaded at a time.
export function NoteList({ editHref, newHref }: NoteListProps) {
  const { t } = useTranslation('notes');
  const notes = useNotes();
  const items = notes.data ?? [];
  const scrollRef = useRef<HTMLDivElement>(null);
  // The React Compiler is not enabled (next.config.ts): nothing memoises the
  // functions the virtualiser returns, which is what this rule warns about.
  // eslint-disable-next-line react-hooks/incompatible-library
  const rows = useVirtualizer({
    count: items.length,
    getScrollElement: () => scrollRef.current,
    estimateSize: () => ROW_HEIGHT,
    overscan: 5,
  });
  const createButton = (
    <Button asChild>
      <Link href={newHref}>{t('new')}</Link>
    </Button>
  );
  // Only a failure of the first page replaces the list; a failure of a later page keeps
  // the notes already shown, says so, and the same button tries that page again.
  const loaded = notes.data !== undefined;
  const failure = notes.status === 'error' && !loaded ? describeError(t, notes.error) : undefined;
  const pageFailure = notes.isFetchNextPageError ? describeError(t, notes.error) : undefined;
  // A failed refresh of notes already shown, or of an empty list, keeps what is shown,
  // says so above it, and offers a new attempt.
  const refreshFailure = loaded && notes.isRefetchError ? describeError(t, notes.error) : undefined;
  return (
    <section aria-labelledby="notes-title" className="flex flex-col">
      <div className="flex flex-wrap items-center justify-between gap-2 p-4">
        <h1 id="notes-title" className="font-heading text-2xl font-medium">
          {t('title')}
        </h1>
        {loaded && items.length > 0 ? createButton : null}
      </div>
      {refreshFailure ? (
        <div className="flex flex-col items-start gap-2 px-4 pt-4">
          <Alert variant="destructive">
            <AlertTitle>{refreshFailure.message}</AlertTitle>
            {refreshFailure.detail ? <AlertDescription>{refreshFailure.detail}</AlertDescription> : null}
          </Alert>
          <Button variant="outline" onClick={() => void notes.refetch()}>
            {t('retry', { ns: 'common' })}
          </Button>
        </div>
      ) : null}
      <AsyncContent
        status={loaded ? 'success' : notes.status}
        isEmpty={items.length === 0}
        texts={{
          loading: t('loading', { ns: 'common' }),
          error: failure ? `${t('loadError')} ${failure.message}` : '',
          ...(failure?.detail ? { errorDetail: failure.detail } : {}),
          retry: t('retry', { ns: 'common' }),
          empty: t('empty'),
          emptyMessage: t('emptyMessage'),
        }}
        onRetry={() => void notes.refetch()}
        emptyAction={createButton}
      >
        <div ref={scrollRef} className="max-h-[70dvh] overflow-y-auto">
          <ul
            data-testid="note-list"
            data-count={items.length}
            className="relative"
            style={{ height: rows.getTotalSize() }}
          >
            {rows.getVirtualItems().map((row) => {
              const note = items[row.index];
              if (!note) return null;
              return (
                <li
                  key={note.id}
                  ref={rows.measureElement}
                  data-index={row.index}
                  aria-posinset={row.index + 1}
                  aria-setsize={items.length}
                  className="absolute top-0 left-0 w-full"
                  style={{ transform: `translateY(${row.start}px)` }}
                >
                  <NoteRow note={note} href={`${editHref}?id=${encodeURIComponent(note.id)}`} />
                </li>
              );
            })}
          </ul>
        </div>
        {pageFailure ? (
          <div className="px-4 pt-4">
            <Alert variant="destructive">
              <AlertTitle>{pageFailure.message}</AlertTitle>
              {pageFailure.detail ? <AlertDescription>{pageFailure.detail}</AlertDescription> : null}
            </Alert>
          </div>
        ) : null}
        {notes.hasNextPage ? (
          <div className="p-4">
            <Button variant="outline" onClick={() => void notes.fetchNextPage()} disabled={notes.isFetchingNextPage}>
              {t('loadMore')}
            </Button>
          </div>
        ) : null}
      </AsyncContent>
    </section>
  );
}
