import { zodResolver } from '@hookform/resolvers/zod';
import { Controller, useForm } from 'react-hook-form';
import { View } from 'react-native';
import { useTranslation } from 'react-i18next';

import { FormField } from '@/ui/common/FormField';
import { Button } from '@/ui/primitives/button';
import { Text } from '@/ui/primitives/text';

import { NOTE_BODY_MAX, NOTE_TITLE_MAX, noteSchema, type NoteInput } from '../noteSchema';

export interface NoteFormProps {
  initial?: NoteInput;
  busy: boolean;
  onSubmit: (input: NoteInput) => void;
}

// Form validated by the Zod schema of the feature before any request.
export function NoteForm({ initial = { title: '', body: '' }, busy, onSubmit }: NoteFormProps) {
  const { t } = useTranslation('notes');
  const { control, handleSubmit } = useForm<NoteInput>({ resolver: zodResolver(noteSchema), defaultValues: initial });
  return (
    <View className="gap-4 p-4">
      <Controller
        control={control}
        name="title"
        render={({ field, fieldState }) => (
          <FormField
            id="note-title"
            label={t('form.title')}
            value={field.value}
            onChangeText={field.onChange}
            onBlur={field.onBlur}
            maxLength={NOTE_TITLE_MAX + 1}
            editable={!busy}
            {...(fieldState.error?.message ? { error: t(fieldState.error.message) } : {})}
          />
        )}
      />
      <Controller
        control={control}
        name="body"
        render={({ field, fieldState }) => (
          <FormField
            id="note-body"
            label={t('form.body')}
            value={field.value}
            onChangeText={field.onChange}
            onBlur={field.onBlur}
            multiline
            editable={!busy}
            maxLength={NOTE_BODY_MAX + 1}
            {...(fieldState.error?.message ? { error: t(fieldState.error.message) } : {})}
          />
        )}
      />
      <Button
        onPress={() => void handleSubmit(onSubmit)()}
        disabled={busy}
        accessibilityLabel={t('save', { ns: 'common' })}
      >
        <Text>{t('save', { ns: 'common' })}</Text>
      </Button>
    </View>
  );
}
