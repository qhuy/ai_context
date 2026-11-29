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

  if (parsed && !parsed.success) return <ErrorState message={t('errors.not_found', { ns: 'common' })} />;

  const failure = save.error ?? remove.error;
  const form = (
    <ScrollView keyboardShouldPersistTaps="handled" contentContainerClassName="pb-4">
      <NoteForm
        key={note.data?.updatedAt ?? 'new'}
        {...(note.data ? { initial: { title: note.data.title, body: note.data.body } } : {})}
        submitting={save.isPending}
        onSubmit={(input) => save.mutate(input, { onSuccess: onDone })}
      />
      {failure ? (
        <Text className="text-destructive px-4" role="alert">
          {describeError(t, failure).message}
        </Text>
      ) : null}
      {id ? (
        <View className="px-4">
          <Button
            variant="destructive"
            disabled={remove.isPending}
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
