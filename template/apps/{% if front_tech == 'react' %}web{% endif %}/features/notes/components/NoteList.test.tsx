import { act, screen, waitFor } from '@testing-library/react';

import { notesTexts } from '@/features/notes/i18n';
import { createFakeBack, makeItems } from '@/lib/testing/fakeBack';
import { LANGUAGE_CASES, press, renderWithApp, THEME_CASES } from '@/lib/testing/render';

import { NoteList } from './NoteList';

const cases = LANGUAGE_CASES.flatMap((language) => THEME_CASES.map((theme) => ({ language, theme })));

describe.each(cases)('NoteList ($language, $theme)', ({ language, theme }) => {
  const texts = notesTexts[language];

  it('shows the loading state, then the notes', async () => {
    const back = createFakeBack({ collections: { notes: makeItems(2, 'Note') } });
    back.delay(20);
    renderWithApp(<NoteList editHref="/notes/edit/" newHref="/notes/new/" />, { back, language, theme });
    expect(screen.getByRole('status')).toBeTruthy();
    expect(await screen.findByText('Note 1')).toBeTruthy();
    expect(screen.getByText('Note 2')).toBeTruthy();
  });

  it('shows the empty state with the create action', async () => {
    renderWithApp(<NoteList editHref="/notes/edit/" newHref="/notes/new/" />, { language, theme });
    expect(await screen.findByRole('heading', { name: texts.empty })).toBeTruthy();
    // next/link adds the trailing slash of next.config.ts in the built app only.
    expect(screen.getByRole('link', { name: texts.new }).getAttribute('href')).toMatch(/^\/notes\/new\/?$/);
  });

  it('names the screen and offers the create action above the notes', async () => {
    const back = createFakeBack({ collections: { notes: makeItems(1, 'Note') } });
    renderWithApp(<NoteList editHref="/notes/edit/" newHref="/notes/new/" />, { back, language, theme });
    expect(await screen.findByRole('heading', { level: 1, name: texts.title })).toBeTruthy();
    expect(await screen.findByRole('link', { name: texts.new })).toBeTruthy();
  });

  it('shows the error state with the support reference, then retries', async () => {
    const back = createFakeBack({ collections: { notes: makeItems(1, 'Note') } });
    back.fail('GET', '/v1/notes', 503, 'unavailable', 1);
    renderWithApp(<NoteList editHref="/notes/edit/" newHref="/notes/new/" />, { back, language, theme });
    const alert = await screen.findByRole('alert');
    expect(alert).toHaveTextContent(texts.loadError);
    expect(screen.getByText(/req-test/)).toBeTruthy();
    await press(screen.getByRole('button', { name: language === 'fr' ? 'Réessayer' : 'Try again' }));
    expect(await screen.findByText('Note 1')).toBeTruthy();
  });
});

describe('NoteList', () => {
  it('links each note to the editor by its id, named by its visible text', async () => {
    renderWithApp(<NoteList editHref="/notes/edit/" newHref="/notes/new/" />, {
      back: createFakeBack({ collections: { notes: makeItems(2, 'Note') } }),
    });
    const first = await screen.findByRole('link', { name: 'Note 1' });
    expect(first.getAttribute('href')).toMatch(/^\/notes\/edit\/?\?id=10000000-0000-4000-8000-000000000001$/);
    expect(screen.getByRole('link', { name: 'Note 2 Body 2' })).toBeTruthy();
    expect(screen.getAllByRole('listitem').map((row) => row.getAttribute('aria-posinset'))).toEqual(['1', '2']);
  });

  it('loads the next page with the cursor of the contract', async () => {
    const back = createFakeBack({ collections: { notes: makeItems(25, 'Note') } });
    const seen: string[] = [];
    const record = back.fetch;
    back.fetch = async (request) => {
      seen.push(new URL(request.url).search);
      return record(request);
    };
    renderWithApp(<NoteList editHref="/notes/edit/" newHref="/notes/new/" />, { back });
    await screen.findByText('Note 1');
    await press(screen.getByText('Show more'));
    await waitFor(() => expect(screen.getByTestId('note-list')).toHaveAttribute('data-count', '25'));
    // Virtualised list (PRF-4): only the first rows are rendered.
    expect(screen.queryByText('Note 25')).toBeNull();
    expect(seen).toEqual(['?limit=20', '?limit=20&cursor=20']);
  });
  it('keeps the notes already loaded when the next page fails, and retries that page (R1-7)', async () => {
    const back = createFakeBack({ collections: { notes: makeItems(25, 'Note') } });
    renderWithApp(<NoteList editHref="/notes/edit/" newHref="/notes/new/" />, { back });
    await screen.findByText('Note 1');
    back.fail('GET', '/v1/notes', 503, 'unavailable', 1);
    await press(screen.getByText('Show more'));
    expect(await screen.findByRole('alert')).toHaveTextContent('The service is unavailable for now.');
    expect(screen.getByText('Note 1')).toBeTruthy();
    await press(screen.getByRole('button', { name: 'Show more' }));
    await waitFor(() => expect(screen.getByTestId('note-list')).toHaveAttribute('data-count', '25'));
    expect(screen.queryByRole('alert')).toBeNull();
  });
  it('keeps the notes and the create action when a refresh fails, says so, and retries (R3-1)', async () => {
    const back = createFakeBack({ collections: { notes: makeItems(2, 'Note') } });
    const { queryClient } = renderWithApp(<NoteList editHref="/notes/edit/" newHref="/notes/new/" />, { back });
    await screen.findByText('Note 1');
    back.fail('GET', '/v1/notes', 503, 'unavailable', 1);
    await act(async () => {
      await queryClient.refetchQueries();
    });
    expect(await screen.findByText('The service is unavailable for now.')).toBeTruthy();
    expect(screen.getByText('Note 1')).toBeTruthy();
    expect(screen.getByRole('link', { name: 'New note' })).toBeTruthy();
    await press(screen.getByRole('button', { name: 'Try again' }));
    await waitFor(() => expect(screen.queryByText('The service is unavailable for now.')).toBeNull());
    expect(screen.getByText('Note 2')).toBeTruthy();
  });
  it('says that the refresh of an empty list failed, and retries (R4-1)', async () => {
    const back = createFakeBack();
    const { queryClient } = renderWithApp(<NoteList editHref="/notes/edit/" newHref="/notes/new/" />, { back });
    expect(await screen.findByRole('heading', { name: 'No notes yet' })).toBeTruthy();
    back.fail('GET', '/v1/notes', 503, 'unavailable', 1);
    await act(async () => {
      await queryClient.refetchQueries();
    });
    expect(await screen.findByText('The service is unavailable for now.')).toBeTruthy();
    expect(screen.getByText('Support reference: req-test')).toBeTruthy();
    expect(screen.getByRole('link', { name: 'New note' })).toBeTruthy();
    await press(screen.getByRole('button', { name: 'Try again' }));
    await waitFor(() => expect(screen.queryByText('The service is unavailable for now.')).toBeNull());
  });
});
