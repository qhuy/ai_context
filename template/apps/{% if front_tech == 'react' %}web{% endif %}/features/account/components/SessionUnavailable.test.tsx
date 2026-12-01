import { screen } from '@testing-library/react';

import { accountTexts } from '@/features/account/i18n';
import { createFakeSession, LANGUAGE_CASES, press, renderWithApp, THEME_CASES } from '@/lib/testing/render';

import { SessionUnavailable } from './SessionUnavailable';

const cases = LANGUAGE_CASES.flatMap((language) => THEME_CASES.map((theme) => ({ language, theme })));

describe.each(cases)('SessionUnavailable ($language, $theme)', ({ language, theme }) => {
  it('says that the session could not be checked, and checks it again on request (R1-8)', async () => {
    const session = createFakeSession('unavailable');
    const restore = vi.spyOn(session, 'restore');
    renderWithApp(<SessionUnavailable />, { session, language, theme });
    expect(screen.getByRole('alert')).toHaveTextContent(accountTexts[language].session.unavailable);
    await press(screen.getByRole('button', { name: language === 'fr' ? 'Réessayer' : 'Try again' }));
    expect(restore).toHaveBeenCalledTimes(1);
  });
});
