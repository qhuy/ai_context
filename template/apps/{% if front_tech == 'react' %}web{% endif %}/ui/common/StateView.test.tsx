import { render, screen } from '@testing-library/react';

import { press } from '@/lib/testing/events';
import { EmptyState, ErrorState, LoadingState } from './StateView';

describe('StateView', () => {
  it('announces the loading state', async () => {
    render(<LoadingState label="Loading…" />);
    expect(screen.getByRole('status')).toHaveTextContent('Loading…');
    expect(screen.getByRole('status')).toHaveAttribute('aria-busy', 'true');
  });

  it('shows the empty state with its action', async () => {
    render(<EmptyState title="Nothing" message="Add one" action={null} />);
    expect(screen.getByRole('heading', { name: 'Nothing' })).toBeTruthy();
    expect(screen.getByText('Add one')).toBeTruthy();
  });

  it('shows the error as an alert and retries', async () => {
    const onRetry = vi.fn();
    render(<ErrorState message="Failed" detail="ref 1" retryLabel="Try again" onRetry={onRetry} />);
    expect(screen.getByRole('alert')).toBeTruthy();
    expect(screen.getByText('ref 1')).toBeTruthy();
    await press(screen.getByRole('button', { name: 'Try again' }));
    expect(onRetry).toHaveBeenCalledTimes(1);
  });

  it('has no retry button without a handler', async () => {
    render(<ErrorState message="Failed" />);
    expect(screen.queryByRole('button')).toBeNull();
  });
});
