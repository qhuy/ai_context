import { fireEvent, render, screen } from '@testing-library/react-native';

import { EmptyState, ErrorState, LoadingState } from './StateView';

describe('StateView', () => {
  it('announces the loading state', async () => {
    await render(<LoadingState label="Loading…" />);
    expect(screen.getByLabelText('Loading…')).toBeTruthy();
    expect(screen.getByRole('progressbar')).toBeTruthy();
  });

  it('shows the empty state with its action', async () => {
    await render(<EmptyState title="Nothing" message="Add one" action={null} />);
    expect(screen.getByRole('heading', { name: 'Nothing' })).toBeTruthy();
    expect(screen.getByText('Add one')).toBeTruthy();
  });

  it('shows the error as an alert and retries', async () => {
    const onRetry = jest.fn();
    await render(<ErrorState message="Failed" detail="ref 1" retryLabel="Try again" onRetry={onRetry} />);
    expect(screen.getByRole('alert')).toBeTruthy();
    expect(screen.getByText('ref 1')).toBeTruthy();
    await fireEvent.press(screen.getByRole('button', { name: 'Try again' }));
    expect(onRetry).toHaveBeenCalledTimes(1);
  });

  it('has no retry button without a handler', async () => {
    await render(<ErrorState message="Failed" />);
    expect(screen.queryByRole('button')).toBeNull();
  });
});
