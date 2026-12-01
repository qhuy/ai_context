'use client';

import { useState } from 'react';
import { useTranslation } from 'react-i18next';

import { describeError } from '@/lib/i18n/errors';
import { ErrorState } from '@/ui/common/StateView';
import { AsyncContent } from '@/ui/partials/AsyncContent';
import { Alert, AlertDescription, AlertTitle } from '@/ui/primitives/alert';
import { Button } from '@/ui/primitives/button';

import { useDeleteNote, useNote, useSaveNote } from '../hooks/useNotes';
import { noteIdSchema } from '../noteSchema';
import { NoteForm } from './NoteForm';

export interface NoteEditorProps {
  // Raw parameter of the address (?id=); anything that is not a UUID is refused before a request.
  id?: string | null;
  onDone: () => void;
}

export function NoteEditor({ id: rawId, onDone }: NoteEditorProps) {
  const { t } = useTranslation('notes');
  const parsed = rawId === undefined ? undefined : noteIdSchema.safeParse(rawId);
  const id = parsed?.success ? parsed.data : undefined;
  const note = useNote(id);
  const save = useSaveNote(id);
  const remove = useDeleteNote();
  // Version of the note the form was filled with (updatedAt), fixed at its first reading.
  const [base, setBase] = useState<string | undefined>();
  if (base === undefined && note.data?.updatedAt !== undefined) setBase(note.data.updatedAt);
  // One operation at a time, and no input while it is under way: nothing typed is lost.
  const busy = save.isPending || remove.isPending;
  const heading = (
    <h1 className="px-4 pt-4 font-heading text-2xl font-medium">{t(rawId === undefined ? 'new' : 'edit')}</h1>
  );

  if (parsed && !parsed.success) {
    return (
      <>
        {heading}
        <ErrorState message={t('errors.not_found', { ns: 'common' })} />
      </>
    );
  }

  const failure = save.error ?? remove.error;
  const failed = failure ? describeError(t, failure) : undefined;
  // The form starts from one version of the note and keeps what is typed: a newer
  // version read meanwhile (another tab, another device) is announced, never applied
  // over the draft; the user loads it on request.
  const current = note.data?.updatedAt;
  const startedFrom = base ?? current;
  const changedElsewhere = startedFrom !== undefined && current !== undefined && current !== startedFrom;
  // Once the note is shown, a failed refresh never takes the form away: the error is
  // shown above it, with a new attempt, and what is typed stays.
  const refreshFailure = note.isError && note.data ? describeError(t, note.error) : undefined;
  const form = (
    <div className="flex flex-col pb-4">
      {refreshFailure ? (
        <div className="flex flex-col items-start gap-2 px-4 pt-4">
          <Alert variant="destructive">
            <AlertTitle>{refreshFailure.message}</AlertTitle>
            {refreshFailure.detail ? <AlertDescription>{refreshFailure.detail}</AlertDescription> : null}
          </Alert>
          <Button variant="outline" onClick={() => void note.refetch()}>
            {t('retry', { ns: 'common' })}
          </Button>
        </div>
      ) : null}
      {changedElsewhere ? (
        <div className="flex flex-col items-start gap-2 px-4 pt-4">
          <Alert>
            <AlertTitle>{t('changedElsewhere')}</AlertTitle>
          </Alert>
          <Button variant="outline" onClick={() => setBase(current)} disabled={busy}>
            {t('reload')}
          </Button>
        </div>
      ) : null}
      <NoteForm
        key={`${note.data?.id ?? 'new'}:${startedFrom ?? ''}`}
        {...(note.data ? { initial: { title: note.data.title, body: note.data.body } } : {})}
        busy={busy}
        onSubmit={(input) => save.mutate(input, { onSuccess: onDone })}
      />
      {failed ? (
        <div className="px-4">
          <Alert variant="destructive">
            <AlertTitle>{failed.message}</AlertTitle>
            {failed.detail ? <AlertDescription>{failed.detail}</AlertDescription> : null}
          </Alert>
        </div>
      ) : null}
      {id ? (
        <div className="px-4 pt-4">
          <Button variant="destructive" disabled={busy} onClick={() => remove.mutate(id, { onSuccess: onDone })}>
            {t('delete')}
          </Button>
        </div>
      ) : null}
    </div>
  );
  if (!id) {
    return (
      <>
        {heading}
        {form}
      </>
    );
  }
  const loadFailure = note.status === 'error' && !note.data ? describeError(t, note.error) : undefined;
  return (
    <>
      {heading}
      <AsyncContent
        status={note.data ? 'success' : note.status}
        texts={{
          loading: t('loading', { ns: 'common' }),
          error: loadFailure?.message ?? '',
          ...(loadFailure?.detail ? { errorDetail: loadFailure.detail } : {}),
          retry: t('retry', { ns: 'common' }),
        }}
        onRetry={() => void note.refetch()}
      >
        {form}
      </AsyncContent>
    </>
  );
}
