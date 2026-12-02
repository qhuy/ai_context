import { ScrollView, View } from 'react-native';
import { useTranslation } from 'react-i18next';

import { describeError } from '@/lib/i18n/errors';
import { ErrorState } from '@/ui/common/StateView';
import { AsyncContent } from '@/ui/partials/AsyncContent';
import { Button } from '@/ui/primitives/button';
import { Text } from '@/ui/primitives/text';

import { useDeleteNote, useNote, useSaveNote } from '../hooks/useNotes';
import { noteIdSchema } from '../noteSchema';
import { NoteForm } from './NoteForm';

export interface NoteEditorProps {
  // Raw route parameter; anything that is not a UUID is refused before a request.
  id?: string | string[];
  onDone: () => void;
}

export function NoteEditor({ id: rawId, onDone }: NoteEditorProps) {
  const { t } = useTranslation('notes');
  const parsed = rawId === undefined ? undefined : noteIdSchema.safeParse(rawId);
  const id = parsed?.success ? parsed.data : undefined;
  const note = useNote(id);
  const save = useSaveNote(id);
  const remove = useDeleteNote();
  // One operation at a time, and no input while it is under way: nothing typed is lost.
  const busy = save.isPending || remove.isPending;

  if (parsed && !parsed.success) return <ErrorState message={t('errors.not_found', { ns: 'common' })} />;

  const failure = save.error ?? remove.error;
  const failed = failure ? describeError(t, failure) : undefined;
  const form = (
    <ScrollView keyboardShouldPersistTaps="handled" contentContainerClassName="pb-4">
      <NoteForm
        key={note.data?.updatedAt ?? 'new'}
        {...(note.data ? { initial: { title: note.data.title, body: note.data.body } } : {})}
        busy={busy}
        onSubmit={(input) => save.mutate(input, { onSuccess: onDone })}
      />
      {failed ? (
        <View className="px-4" role="alert" accessible>
          <Text className="text-destructive">{failed.message}</Text>
          {failed.detail ? <Text className="text-muted-foreground text-sm">{failed.detail}</Text> : null}
        </View>
      ) : null}
      {id ? (
        <View className="px-4">
          <Button
            variant="destructive"
            disabled={busy}
            onPress={() => remove.mutate(id, { onSuccess: onDone })}
            accessibilityLabel={t('delete')}
          >
            <Text>{t('delete')}</Text>
          </Button>
        </View>
      ) : null}
    </ScrollView>
  );
  if (!id) return form;
  const loadFailure = note.status === 'error' ? describeError(t, note.error) : undefined;
  return (
    <AsyncContent
      status={note.status}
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
  );
}
