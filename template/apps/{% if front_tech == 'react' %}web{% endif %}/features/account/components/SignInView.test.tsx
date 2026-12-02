import { screen } from '@testing-library/react';

import { accountTexts } from '@/features/account/i18n';
import { createFakeSession, LANGUAGE_CASES, press, renderWithApp, THEME_CASES } from '@/lib/testing/render';

import { SignInView } from './SignInView';

const cases = LANGUAGE_CASES.flatMap((language) => THEME_CASES.map((theme) => ({ language, theme })));

describe.each(cases)('SignInView ($language, $theme)', ({ language, theme }) => {
  const texts = accountTexts[language].signIn;

  it('names the screen and starts the sign-in on the back', async () => {
    const session = createFakeSession('signed-out');
    const { back } = renderWithApp(<SignInView />, { session, language, theme });
    expect(screen.getByRole('heading', { level: 1, name: texts.title })).toBeTruthy();
    expect(screen.getByText(texts.message)).toBeTruthy();
    await press(screen.getByRole('button', { name: texts.action }));
    expect(session.signIn).toHaveBeenCalledTimes(1);
    // No password field, no request: the sign-in happens on the back (ASVS V2.1.1).
    expect(document.querySelector('input')).toBeNull();
    expect(back.calls).toEqual([]);
  });
});
