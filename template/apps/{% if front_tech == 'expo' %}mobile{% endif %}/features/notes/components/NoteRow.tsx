import { memo } from 'react';
import { Pressable } from 'react-native';
import { useTranslation } from 'react-i18next';

import { Text } from '@/ui/primitives/text';

import type { Note } from '../api';

export interface NoteRowProps {
  note: Note;
  onOpen: (id: string) => void;
}

// One line of the list: memoised, the press handler receives the id (no closure
// recreated per row by the list).
export const NoteRow = memo(function NoteRow({ note, onOpen }: NoteRowProps) {
  const { t } = useTranslation('notes');
  return (
    <Pressable
      onPress={() => onOpen(note.id)}
      accessibilityRole="button"
      // The name comes from the visible text (WCAG 2.5.3); the hint says what a press does.
      accessibilityHint={t('open')}
      className="border-border active:bg-accent min-h-11 justify-center border-b px-4 py-3 web:focus-visible:bg-accent"
    >
      <Text className="font-medium" numberOfLines={1}>
        {note.title}
      </Text>
      {note.body ? (
        <Text className="text-muted-foreground text-sm" numberOfLines={2}>
          {note.body}
        </Text>
      ) : null}
    </Pressable>
  );
});
