import { useMutation, useQueryClient, type QueryClient } from '@tanstack/react-query';
import { act, fireEvent, render, screen } from '@testing-library/react-native';
import { Pressable } from 'react-native';

import { SessionProvider } from '@/lib/auth';
import { createFakeSession } from '@/lib/testing/render';

import { SessionCache } from './SessionCache';

// One cache per session: an operation of a user cannot write in the cache of the next.
it('keeps a late result out of the cache of the next user (I2)', async () => {
  const session = createFakeSession();
  const seen: QueryClient[] = [];
  const pending = { finish: () => undefined as void };
  function Save() {
    const queryClient = useQueryClient();
    if (seen.at(-1) !== queryClient) seen.push(queryClient);
    const save = useMutation({
      mutationFn: () => new Promise<void>((resolve) => void Object.assign(pending, { finish: resolve })),
      onSuccess: () => void queryClient.setQueryData(['notes'], 'private note of Alice'),
    });
    return <Pressable testID="save" onPress={() => save.mutate()} />;
  }
  await render(
    <SessionProvider session={session}>
      <SessionCache>
        <Save />
      </SessionCache>
    </SessionProvider>,
  );
  seen[0]?.setQueryData(['me'], 'Alice');
  await fireEvent.press(screen.getByTestId('save'));
  await act(async () => {
    session.nextUser();
    session.setStatus('signed-out');
    session.setStatus('signed-in');
  });
  await act(async () => pending.finish());
  const current = seen.at(-1);
  expect(current).not.toBe(seen[0]);
  expect(current?.getQueryCache().getAll()).toEqual([]);
  expect(seen[0]?.getQueryData(['me'])).toBeUndefined();
});
