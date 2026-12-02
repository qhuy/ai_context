import { useCallback } from 'react';
import { FlatList, View } from 'react-native';
import { useTranslation } from 'react-i18next';

import { describeError } from '@/lib/i18n/errors';
import { AsyncContent } from '@/ui/partials/AsyncContent';
import { Button } from '@/ui/primitives/button';
import { Text } from '@/ui/primitives/text';

import type { Note } from '../api';
import { useNotes } from '../hooks/useNotes';
import { NoteRow } from './NoteRow';

export interface NoteListProps {
  onOpen: (id: string) => void;
  onCreate: () => void;
}

const keyExtractor = (note: Note) => note.id;

// Notes of the signed-in user: virtualised list, one page loaded at a time.
export function NoteList({ onOpen, onCreate }: NoteListProps) {
  const { t } = useTranslation('notes');
  const notes = useNotes();
  const renderItem = useCallback(({ item }: { item: Note }) => <NoteRow note={item} onOpen={onOpen} />, [onOpen]);
  const createButton = (
    <Button onPress={onCreate} accessibilityLabel={t('new')}>
      <Text>{t('new')}</Text>
    </Button>
  );
  const failure = notes.status === 'error' ? describeError(t, notes.error) : undefined;
  return (
    <AsyncContent
      status={notes.status}
      isEmpty={notes.data?.length === 0}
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
      <FlatList
        testID="note-list"
        data={notes.data}
        keyExtractor={keyExtractor}
        renderItem={renderItem}
        onEndReachedThreshold={0.5}
        onEndReached={() => {
          if (notes.hasNextPage && !notes.isFetchingNextPage) void notes.fetchNextPage();
        }}
        ListHeaderComponent={<View className="p-4">{createButton}</View>}
        ListFooterComponent={
          notes.hasNextPage ? (
            <View className="p-4">
              <Button variant="outline" onPress={() => void notes.fetchNextPage()} disabled={notes.isFetchingNextPage}>
                <Text>{t('loadMore')}</Text>
              </Button>
            </View>
          ) : undefined
        }
      />
    </AsyncContent>
  );
}
