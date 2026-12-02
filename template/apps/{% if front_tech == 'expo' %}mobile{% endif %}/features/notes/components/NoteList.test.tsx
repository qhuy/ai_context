import { fireEvent, screen, waitFor } from '@testing-library/react-native';

import { notesTexts } from '@/features/notes/i18n';
import { createFakeBack, makeItems } from '@/lib/testing/fakeBack';
import { LANGUAGE_CASES, renderWithApp, THEME_CASES } from '@/lib/testing/render';

import { NoteList } from './NoteList';

const cases = LANGUAGE_CASES.flatMap((language) => THEME_CASES.map((theme) => ({ language, theme })));

describe.each(cases)('NoteList ($language, $theme)', ({ language, theme }) => {
  const texts = notesTexts[language];

  it('shows the loading state, then the notes', async () => {
    const back = createFakeBack({ collections: { notes: makeItems(2, 'Note') } });
    back.delay(20);
    await renderWithApp(<NoteList onOpen={jest.fn()} onCreate={jest.fn()} />, { back, language, theme });
    expect(screen.getByRole('progressbar')).toBeTruthy();
    expect(await screen.findByText('Note 1')).toBeTruthy();
    expect(screen.getByText('Note 2')).toBeTruthy();
  });

  it('shows the empty state with the create action', async () => {
    const onCreate = jest.fn();
    await renderWithApp(<NoteList onOpen={jest.fn()} onCreate={onCreate} />, { language, theme });
    expect(await screen.findByRole('heading', { name: texts.empty })).toBeTruthy();
    await fireEvent.press(screen.getByRole('button', { name: texts.new }));
    expect(onCreate).toHaveBeenCalled();
  });

  it('shows the error state with the support reference, then retries', async () => {
    const back = createFakeBack({ collections: { notes: makeItems(1, 'Note') } });
    back.fail('GET', '/v1/notes', 503, 'unavailable', 1);
    await renderWithApp(<NoteList onOpen={jest.fn()} onCreate={jest.fn()} />, { back, language, theme });
    const alert = await screen.findByRole('alert');
    expect(alert.props.children).toContain(texts.loadError);
    expect(screen.getByText(/req-test/)).toBeTruthy();
    await fireEvent.press(screen.getByRole('button', { name: language === 'fr' ? 'Réessayer' : 'Try again' }));
    expect(await screen.findByText('Note 1')).toBeTruthy();
  });
});

describe('NoteList', () => {
  it('opens a note by its id', async () => {
    const onOpen = jest.fn();
    await renderWithApp(<NoteList onOpen={onOpen} onCreate={jest.fn()} />, {
      back: createFakeBack({ collections: { notes: makeItems(1, 'Note') } }),
    });
    await fireEvent.press(await screen.findByRole('button', { name: 'Note 1' }));
    expect(onOpen).toHaveBeenCalledWith('10000000-0000-4000-8000-000000000001');
  });

  it('loads the next page with the cursor of the contract', async () => {
    const back = createFakeBack({ collections: { notes: makeItems(25, 'Note') } });
    const seen: string[] = [];
    const record = back.fetch;
    back.fetch = async (request) => {
      seen.push(new URL(request.url).search);
      return record(request);
    };
    await renderWithApp(<NoteList onOpen={jest.fn()} onCreate={jest.fn()} />, { back });
    await screen.findByText('Note 1');
    await fireEvent.press(screen.getByText('Show more'));
    await waitFor(() => expect(screen.getByTestId('note-list').props.data).toHaveLength(25));
    // Virtualised list (PRF-4): only the first rows are rendered.
    expect(screen.queryByText('Note 25')).toBeNull();
    expect(seen).toEqual(['?limit=20', '?limit=20&cursor=20']);
  });
});
