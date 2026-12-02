import { zodResolver } from '@hookform/resolvers/zod';
import { useForm } from 'react-hook-form';
import { useTranslation } from 'react-i18next';

import { FormField } from '@/ui/common/FormField';
import { Button } from '@/ui/primitives/button';

import { NOTE_BODY_MAX, NOTE_TITLE_MAX, noteSchema, type NoteInput } from '../noteSchema';

export interface NoteFormProps {
  initial?: NoteInput;
  busy: boolean;
  onSubmit: (input: NoteInput) => void;
}

// Form validated by the Zod schema of the feature before any request.
export function NoteForm({ initial = { title: '', body: '' }, busy, onSubmit }: NoteFormProps) {
  const { t } = useTranslation('notes');
  const {
    register,
    handleSubmit,
    formState: { errors },
  } = useForm<NoteInput>({ resolver: zodResolver(noteSchema), defaultValues: initial });
  const message = (key?: string) => (key ? { error: t(key) } : {});
  return (
    <form className="flex flex-col gap-4 p-4" noValidate onSubmit={(event) => void handleSubmit(onSubmit)(event)}>
      <FormField
        id="note-title"
        label={t('form.title')}
        maxLength={NOTE_TITLE_MAX + 1}
        readOnly={busy}
        {...message(errors.title?.message)}
        {...register('title')}
      />
      <FormField
        id="note-body"
        label={t('form.body')}
        multiline
        maxLength={NOTE_BODY_MAX + 1}
        readOnly={busy}
        {...message(errors.body?.message)}
        {...register('body')}
      />
      <Button type="submit" disabled={busy} className="self-start">
        {t('save', { ns: 'common' })}
      </Button>
    </form>
  );
}
