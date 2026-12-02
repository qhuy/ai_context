import { act, fireEvent, screen, waitFor } from '@testing-library/react-native';

import { accountTexts } from '@/features/account/i18n';
import { createFakeSession, LANGUAGE_CASES, renderWithApp, THEME_CASES } from '@/lib/testing/render';

import { SignInView } from './SignInView';

const cases = LANGUAGE_CASES.flatMap((language) => THEME_CASES.map((theme) => ({ language, theme })));

describe.each(cases)('SignInView ($language, $theme)', ({ language, theme }) => {
  const texts = accountTexts[language].signIn;

  it('starts the sign-in of the session', async () => {
    const session = createFakeSession('signed-out');
    await renderWithApp(<SignInView />, { session, language, theme });
    expect(screen.getByRole('heading', { name: texts.title })).toBeTruthy();
    await fireEvent.press(screen.getByRole('button', { name: texts.action }));
    expect(session.signIn).toHaveBeenCalledTimes(1);
  });

  it('shows a failed sign-in', async () => {
    const session = createFakeSession('signed-out');
    session.signIn.mockRejectedValueOnce(new Error('boom'));
    await renderWithApp(<SignInView />, { session, language, theme });
    await fireEvent.press(screen.getByRole('button', { name: texts.action }));
    expect(await screen.findByRole('alert')).toBeTruthy();
    expect(screen.getByText(texts.failed)).toBeTruthy();
  });

  it('says that the device could not erase the session, and erases it again', async () => {
    const session = createFakeSession('signed-out');
    session.purgePending.mockReturnValue(true);
    session.retryPurge.mockResolvedValueOnce(false).mockImplementationOnce(async () => {
      session.purgePending.mockReturnValue(false);
      session.notifyPurge();
      return true;
    });
    await renderWithApp(<SignInView />, { session, language, theme });
    expect(screen.getByText(texts.purgePending)).toBeTruthy();
    await fireEvent.press(screen.getByRole('button', { name: texts.purgeRetry }));
    expect(await screen.findByText(texts.purgePending)).toBeTruthy();
    await fireEvent.press(screen.getByRole('button', { name: texts.purgeRetry }));
    await waitFor(() => expect(screen.queryByText(texts.purgePending)).toBeNull());
  });

  it('shows a failed erasure that becomes known after the screen is shown', async () => {
    const session = createFakeSession('signed-out');
    await renderWithApp(<SignInView />, { session, language, theme });
    expect(screen.queryByText(texts.purgePending)).toBeNull();
    session.purgePending.mockReturnValue(true);
    await act(async () => session.notifyPurge());
    expect(screen.getByText(texts.purgePending)).toBeTruthy();
  });

  it('says when the sign-in was cancelled', async () => {
    const session = createFakeSession('signed-out');
    session.signIn.mockResolvedValueOnce('cancelled');
    await renderWithApp(<SignInView />, { session, language, theme });
    await fireEvent.press(screen.getByRole('button', { name: texts.action }));
    expect(await screen.findByText(texts.cancelled)).toBeTruthy();
  });
});
