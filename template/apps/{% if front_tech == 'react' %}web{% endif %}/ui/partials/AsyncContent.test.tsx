import { render, screen } from '@testing-library/react';

import { press } from '@/lib/testing/events';

import { AsyncContent } from './AsyncContent';
import { PageFrame } from './PageFrame';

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
  ] as const)('%s (empty: %s) shows %s', (status, isEmpty, expected) => {
    render(
      <AsyncContent status={status} isEmpty={isEmpty} texts={texts} onRetry={vi.fn()}>
        <p>{'Content'}</p>
      </AsyncContent>,
    );
    expect(screen.getAllByText(expected).length).toBeGreaterThan(0);
  });

  it('retries from the error state', async () => {
    const onRetry = vi.fn();
    render(
      <AsyncContent status="error" texts={texts} onRetry={onRetry}>
        <p>{'Content'}</p>
      </AsyncContent>,
    );
    expect(screen.getByRole('alert')).toHaveTextContent('Failed');
    expect(screen.getByText('ref 9')).toBeTruthy();
    await press(screen.getByRole('button', { name: 'Retry' }));
    expect(onRetry).toHaveBeenCalled();
  });
});

describe('PageFrame', () => {
  it('puts the brand and the actions in a banner, the content in the main landmark', () => {
    render(
      <PageFrame brand="App" actions={<a href="/profile/">{'Profile'}</a>}>
        <p>{'Inside'}</p>
      </PageFrame>,
    );
    expect(screen.getByRole('banner')).toHaveTextContent('App');
    expect(screen.getByRole('navigation')).toContainElement(screen.getByRole('link', { name: 'Profile' }));
    expect(screen.getByRole('main')).toHaveTextContent('Inside');
  });
});
