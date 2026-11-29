import { fireEvent, render, screen } from '@testing-library/react-native';

import { Text } from '@/ui/primitives/text';

import { AsyncContent } from './AsyncContent';
import { Screen } from './Screen';

const texts = {
  loading: 'Loading',
  error: 'Failed',
  errorDetail: 'ref 9',
  retry: 'Retry',
  empty: 'Empty',
  emptyMessage: 'Add one',
};

describe('AsyncContent', () => {
  it.each([
    ['pending', false, 'Loading'],
    ['error', false, 'Failed'],
    ['success', true, 'Empty'],
    ['success', false, 'Content'],
  ] as const)('%s (empty: %s) shows %s', async (status, isEmpty, expected) => {
    await render(
      <AsyncContent status={status} isEmpty={isEmpty} texts={texts} onRetry={jest.fn()}>
        <Text>Content</Text>
      </AsyncContent>,
    );
    expect(screen.getAllByText(expected).length).toBeGreaterThan(0);
  });

  it('retries from the error state', async () => {
    const onRetry = jest.fn();
    await render(
      <AsyncContent status="error" texts={texts} onRetry={onRetry}>
        <Text>Content</Text>
      </AsyncContent>,
    );
    expect(screen.getByText('ref 9')).toBeTruthy();
    await fireEvent.press(screen.getByRole('button', { name: 'Retry' }));
    expect(onRetry).toHaveBeenCalled();
  });
});

describe('Screen', () => {
  it('renders its content inside the safe areas', async () => {
    await render(
      <Screen>
        <Text>Inside</Text>
      </Screen>,
    );
    expect(screen.getByText('Inside')).toBeTruthy();
  });
});
