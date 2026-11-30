import { memo } from 'react';
import { useTranslation } from 'react-i18next';

import { Button } from '@/ui/primitives/button';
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
    <Button
      variant="ghost"
      onPress={() => onOpen(note.id)}
      // The name comes from the visible text (WCAG 2.5.3); the hint says what a press does.
      accessibilityHint={t('open')}
      className="border-border h-auto min-h-11 flex-col items-start justify-center gap-0 rounded-none border-b px-4 py-3 web:whitespace-normal"
    >
      <Text className="font-medium" numberOfLines={1}>
        {note.title}
      </Text>
      {note.body ? (
        <Text className="text-muted-foreground text-sm" numberOfLines={2}>
          {note.body}
        </Text>
      ) : null}
    </Button>
  );
});
