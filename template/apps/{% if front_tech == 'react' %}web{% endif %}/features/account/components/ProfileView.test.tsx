import { act, screen, waitFor } from '@testing-library/react';

import { accountTexts } from '@/features/account/i18n';
import { createFakeBack } from '@/lib/testing/fakeBack';
import { createFakeSession, LANGUAGE_CASES, press, renderWithApp, THEME_CASES } from '@/lib/testing/render';

import { ProfileView } from './ProfileView';

const cases = LANGUAGE_CASES.flatMap((language) => THEME_CASES.map((theme) => ({ language, theme })));

describe.each(cases)('ProfileView ($language, $theme)', ({ language, theme }) => {
  const texts = accountTexts[language].profile;

  it('shows the loading state, then the account', async () => {
    const back = createFakeBack();
    back.delay(20);
    renderWithApp(<ProfileView />, { back, language, theme });
    expect(screen.getByRole('status')).toBeTruthy();
    expect(await screen.findByText('alice-sub')).toBeTruthy();
    expect(screen.getByText('user')).toBeTruthy();
  });

  it('shows the error state and retries', async () => {
    const back = createFakeBack();
    back.fail('GET', '/v1/me', 500, 'internal_error', 1);
    renderWithApp(<ProfileView />, { back, language, theme });
    expect(await screen.findByRole('alert')).toBeTruthy();
    await press(screen.getByRole('button', { name: language === 'fr' ? 'Réessayer' : 'Try again' }));
    expect(await screen.findByText('alice-sub')).toBeTruthy();
  });

  it('shows an account without role', async () => {
    const back = createFakeBack();
    if (back.me) back.me.roles = [];
    renderWithApp(<ProfileView />, { back, language, theme });
    expect(await screen.findByText(texts.noRole)).toBeTruthy();
  });
});

describe('ProfileView', () => {
  it('signs out and drops every cached user datum', async () => {
    const { session, queryClient } = renderWithApp(<ProfileView />, { guarded: true });
    await screen.findByText('alice-sub');
    await press(screen.getByText('Sign out'));
    await waitFor(() => expect(session.signOut).toHaveBeenCalledTimes(1));
    await waitFor(() => expect(queryClient.getQueryCache().getAll()).toHaveLength(0));
  });

  it('says that the sign-out failed and keeps the screen', async () => {
    const session = createFakeSession();
    session.signOut.mockRejectedValueOnce(new Error('offline'));
    renderWithApp(<ProfileView />, { session, guarded: true });
    await screen.findByText('alice-sub');
    await press(screen.getByText('Sign out'));
    expect(await screen.findByText('You could not be signed out. Try again.')).toBeTruthy();
  });

  it('deletes the account with DELETE /v1/me after confirmation, then purges the local state (PRV-1)', async () => {
    const back = createFakeBack();
    const { session, queryClient } = renderWithApp(<ProfileView />, { back, guarded: true });
    await screen.findByText('alice-sub');
    await press(screen.getByText('Delete my account'));
    expect(back.calls.some((c) => c.method === 'DELETE')).toBe(false);
    await press(screen.getByText('Confirm the permanent deletion'));
    await waitFor(() => expect(session.signOut).toHaveBeenCalledTimes(1));
    expect(back.calls.filter((c) => c.method === 'DELETE').map((c) => c.path)).toEqual(['/v1/me']);
    expect(back.me).toBeNull();
    expect(session.getStatus()).toBe('signed-out');
    await waitFor(() => expect(queryClient.getQueryCache().getAll()).toHaveLength(0));
  });

  it('sends nothing between the deletion and the end of the session: the back would create the account again', async () => {
    const back = createFakeBack();
    const session = createFakeSession();
    const rendered = renderWithApp(<ProfileView />, { back, session, guarded: true });
    await screen.findByText('alice-sub');
    session.signOut.mockImplementationOnce(async () => {
      await rendered.queryClient.invalidateQueries(); // focus, reconnection, another screen…
      session.setStatus('signed-out');
    });
    await press(screen.getByText('Delete my account'));
    await press(screen.getByText('Confirm the permanent deletion'));
    await waitFor(() => expect(session.getStatus()).toBe('signed-out'));
    const deletion = back.calls.findIndex((c) => c.method === 'DELETE');
    expect(back.calls.slice(deletion + 1)).toEqual([]);
  });

  it('deletes only once the requests already sent have ended (E1)', async () => {
    const back = createFakeBack();
    const session = createFakeSession();
    const { queryClient } = renderWithApp(<ProfileView />, { back, session, guarded: true });
    await screen.findByText('alice-sub');
    const order: string[] = [];
    let release: () => void = () => undefined;
    const gate = new Promise<void>((resolve) => (release = resolve));
    back.onRequest = async (request) => {
      if (request.method === 'GET') await gate;
      order.push(request.method);
    };
    void queryClient.refetchQueries({ queryKey: ['/v1/me'] });
    await press(screen.getByText('Delete my account'));
    await press(screen.getByText('Confirm the permanent deletion'));
    await new Promise((resolve) => setTimeout(resolve, 20));
    expect(order).toEqual([]);
    release();
    await waitFor(() => expect(session.signOut).toHaveBeenCalledTimes(1));
    expect(order).toEqual(['GET', 'DELETE']);
  });

  it('never deletes the account of the next user (G1)', async () => {
    const back = createFakeBack();
    const session = createFakeSession();
    const { queryClient } = renderWithApp(<ProfileView />, { back, session, guarded: true });
    await screen.findByText('alice-sub');
    let release: () => void = () => undefined;
    const gate = new Promise<void>((resolve) => (release = resolve));
    back.onRequest = (request) => (request.method === 'GET' ? gate : Promise.resolve());
    void queryClient.refetchQueries({ queryKey: ['/v1/me'] });
    await press(screen.getByText('Delete my account'));
    await press(screen.getByText('Confirm the permanent deletion'));
    session.nextUser();
    release();
    expect(await screen.findByText('Your session has expired. Sign in again.')).toBeTruthy();
    expect(back.calls.some((c) => c.method === 'DELETE')).toBe(false);
    expect(session.signOut).not.toHaveBeenCalled();
    // The next user is not held by the deletion given up.
    await expect(session.transport.authorize(new Request('https://api.test/v1/notes'))).resolves.toBeTruthy();
  });

  it('never signs the next user out at the end of a deletion (G1)', async () => {
    const back = createFakeBack();
    const session = createFakeSession();
    renderWithApp(<ProfileView />, { back, session, guarded: true });
    await screen.findByText('alice-sub');
    back.onRequest = async (request) => {
      if (request.method === 'DELETE') session.nextUser();
    };
    await press(screen.getByText('Delete my account'));
    await press(screen.getByText('Confirm the permanent deletion'));
    await waitFor(() => expect(back.calls.some((c) => c.method === 'DELETE')).toBe(true));
    await new Promise((resolve) => setTimeout(resolve, 20));
    expect(session.signOut).not.toHaveBeenCalled();
  });

  it('offers neither the sign-out during a deletion, nor the deletion during a sign-out (G1)', async () => {
    const back = createFakeBack();
    const session = createFakeSession();
    session.signOut.mockImplementation(() => new Promise(() => undefined));
    renderWithApp(<ProfileView />, { back, session, guarded: true });
    await screen.findByText('alice-sub');
    await press(screen.getByText('Delete my account'));
    await press(screen.getByRole('button', { name: 'Sign out' }));
    await waitFor(() => expect(screen.getByRole('button', { name: 'Confirm the permanent deletion' })).toBeDisabled());
  });

  it('gives the deletion up, and says so, when a request never ends (E1)', async () => {
    vi.useFakeTimers({ shouldAdvanceTime: true });
    try {
      const back = createFakeBack();
      const { session, queryClient } = renderWithApp(<ProfileView />, { back, guarded: true });
      await screen.findByText('alice-sub');
      back.onRequest = (request) => (request.method === 'GET' ? new Promise(() => undefined) : Promise.resolve());
      void queryClient.refetchQueries({ queryKey: ['/v1/me'] });
      await press(screen.getByText('Delete my account'));
      await press(screen.getByText('Confirm the permanent deletion'));
      await act(async () => {
        await vi.advanceTimersByTimeAsync(11_000);
      });
      expect(screen.getByText('Cannot connect. Check your network.')).toBeTruthy();
      expect(back.calls.some((c) => c.method === 'DELETE')).toBe(false);
      expect(session.signOut).not.toHaveBeenCalled();
      // The app is not stuck: other requests go through again.
      await expect(session.transport.authorize(new Request('https://api.test/v1/notes'))).resolves.toBeTruthy();
    } finally {
      vi.useRealTimers();
    }
  });

  it.each([403, 404, 500])('keeps the sign-out at hand when the profile answers %i (E3)', async (status) => {
    const back = createFakeBack();
    back.fail('GET', '/v1/me', status, status === 403 ? 'forbidden' : 'internal_error');
    const { session } = renderWithApp(<ProfileView />, { back, guarded: true });
    expect(await screen.findByRole('alert')).toBeTruthy();
    await press(screen.getByRole('button', { name: 'Sign out' }));
    await waitFor(() => expect(session.signOut).toHaveBeenCalledTimes(1));
  });

  it.each([
    [403, 'forbidden', 'You do not have access to this resource.'],
    [429, 'rate_limited', 'Too many requests. Wait before trying again.'],
  ])('keeps the session when the back refuses the deletion (%i), and says so', async (status, code, text) => {
    const back = createFakeBack();
    back.fail('DELETE', '/v1/me', status, code);
    const { session } = renderWithApp(<ProfileView />, { back, guarded: true });
    await screen.findByText('alice-sub');
    await press(screen.getByText('Delete my account'));
    await press(screen.getByText('Confirm the permanent deletion'));
    expect(await screen.findByText(text)).toBeTruthy();
    expect(session.signOut).not.toHaveBeenCalled();
    // Requests go through again: the app is not stuck by a refused deletion.
    await expect(session.transport.authorize(new Request('https://api.test/v1/notes'))).resolves.toBeTruthy();
    await press(screen.getByText('Cancel'));
    expect(screen.getByText('Delete my account')).toBeTruthy();
  });

  // The account may be deleted: nothing may read it again, or the back would register
  // it again; the session ends, whatever the late answer is (I1).
  it.each([500, 503, 'never answers', 'network'])(
    'ends the session when the result of the deletion is unknown (%s)',
    async (kind) => {
      vi.useFakeTimers({ shouldAdvanceTime: true });
      try {
        const back = createFakeBack();
        const session = createFakeSession();
        session.signOut.mockImplementation(async () => undefined);
        const { queryClient } = renderWithApp(<ProfileView />, { back, session, guarded: true });
        await act(async () => {
          await vi.advanceTimersByTimeAsync(10);
        });
        let release: () => void = () => undefined;
        if (typeof kind === 'number') back.fail('DELETE', '/v1/me', kind, 'unavailable');
        else {
          back.onRequest = (request) => {
            if (request.method !== 'DELETE') return Promise.resolve();
            if (kind === 'network') return Promise.reject(new TypeError('Network request failed'));
            return new Promise((resolve) => (release = resolve));
          };
        }
        await press(screen.getByText('Delete my account'));
        await press(screen.getByText('Confirm the permanent deletion'));
        await act(async () => {
          await vi.advanceTimersByTimeAsync(31_000);
        });
        expect(session.signOut).toHaveBeenCalledTimes(1);
        expect(screen.getByText(/could not be confirmed/)).toBeTruthy();
        const deletion = back.calls.findIndex((c) => c.method === 'DELETE');
        release();
        await act(async () => {
          await queryClient.invalidateQueries();
          await vi.advanceTimersByTimeAsync(10);
        });
        expect(back.calls.slice(deletion + 1)).toEqual([]);
      } finally {
        vi.useRealTimers();
      }
    },
  );
  it('gives the support reference of a refused deletion (R2-2)', async () => {
    const back = createFakeBack();
    back.fail('DELETE', '/v1/me', 403, 'forbidden');
    renderWithApp(<ProfileView />, { back, guarded: true });
    await screen.findByText('alice-sub');
    await press(screen.getByText('Delete my account'));
    await press(screen.getByText('Confirm the permanent deletion'));
    expect(await screen.findByText('You do not have access to this resource.')).toBeTruthy();
    expect(screen.getByText('Support reference: req-test')).toBeTruthy();
  });
});
