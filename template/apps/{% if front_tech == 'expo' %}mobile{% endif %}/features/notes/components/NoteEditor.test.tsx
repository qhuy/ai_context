import { fireEvent, screen, waitFor } from '@testing-library/react-native';

import { notesTexts } from '@/features/notes/i18n';
import { createFakeBack, makeItems } from '@/lib/testing/fakeBack';
import { LANGUAGE_CASES, renderWithApp, THEME_CASES } from '@/lib/testing/render';

import { NoteEditor } from './NoteEditor';

const ID = '10000000-0000-4000-8000-000000000001';
const cases = LANGUAGE_CASES.flatMap((language) => THEME_CASES.map((theme) => ({ language, theme })));

describe.each(cases)('NoteEditor ($language, $theme)', ({ language, theme }) => {
  const texts = notesTexts[language];
  const save = language === 'fr' ? 'Enregistrer' : 'Save';

  it('refuses an empty title before any request, then creates the note', async () => {
    const onDone = jest.fn();
    const { back } = await renderWithApp(<NoteEditor onDone={onDone} />, { language, theme });
    await fireEvent.press(screen.getByRole('button', { name: save }));
    expect(await screen.findByText(texts.form.titleRequired)).toBeTruthy();
    expect(back.calls).toHaveLength(0);
    await fireEvent.changeText(screen.getByLabelText(texts.form.title), 'Groceries');
    await fireEvent.changeText(screen.getByLabelText(texts.form.body), 'Milk');
    await fireEvent.press(screen.getByRole('button', { name: save }));
    await waitFor(() => expect(onDone).toHaveBeenCalled());
    expect(back.items('notes')[0]).toMatchObject({ title: 'Groceries', body: 'Milk' });
  });

  it('loads a note (loading, then success) and saves the change', async () => {
    const back = createFakeBack({ collections: { notes: makeItems(1, 'Note') } });
    back.delay(20);
    const onDone = jest.fn();
    await renderWithApp(<NoteEditor id={ID} onDone={onDone} />, { back, language, theme });
    expect(screen.getByRole('progressbar')).toBeTruthy();
    const title = await screen.findByDisplayValue('Note 1');
    await fireEvent.changeText(title, 'Renamed');
    await fireEvent.press(screen.getByRole('button', { name: save }));
    await waitFor(() => expect(onDone).toHaveBeenCalled());
    expect(back.items('notes')[0]?.title).toBe('Renamed');
  });

  it('shows the error state of a note that cannot be loaded', async () => {
    const back = createFakeBack();
    await renderWithApp(<NoteEditor id={ID} onDone={jest.fn()} />, { back, language, theme });
    expect(await screen.findByRole('alert')).toBeTruthy();
    expect(screen.getByText(/req-test/)).toBeTruthy();
  });
});

describe('NoteEditor', () => {
  it('refuses a route parameter that is not a UUID, without a request', async () => {
    const { back } = await renderWithApp(<NoteEditor id="../../etc" onDone={jest.fn()} />);
    expect(screen.getByRole('alert')).toBeTruthy();
    expect(back.calls).toHaveLength(0);
  });

  it.each(['save', 'delete'])('offers no other action, and no input, while the %s is under way (K2)', async (first) => {
    const back = createFakeBack({ collections: { notes: makeItems(1, 'Note') } });
    await renderWithApp(<NoteEditor id={ID} onDone={jest.fn()} />, { back });
    await screen.findByDisplayValue('Note 1');
    back.onRequest = (request) => (request.method === 'GET' ? Promise.resolve() : new Promise(() => undefined));
    await fireEvent.press(screen.getByRole('button', { name: first === 'save' ? 'Save' : 'Delete' }));
    await waitFor(() => expect(screen.getByRole('button', { name: 'Save' })).toBeDisabled());
    expect(screen.getByRole('button', { name: 'Delete' })).toBeDisabled();
    expect(screen.getByLabelText('Title').props.editable).toBe(false);
    expect(screen.getByLabelText('Content').props.editable).toBe(false);
    await fireEvent.press(screen.getByRole('button', { name: first === 'save' ? 'Delete' : 'Save' }));
    expect(back.calls.filter((c) => c.method !== 'GET')).toHaveLength(1);
  });

  it('deletes the note', async () => {
    const back = createFakeBack({ collections: { notes: makeItems(1, 'Note') } });
    const onDone = jest.fn();
    await renderWithApp(<NoteEditor id={ID} onDone={onDone} />, { back });
    await screen.findByDisplayValue('Note 1');
    await fireEvent.press(screen.getByRole('button', { name: 'Delete' }));
    await waitFor(() => expect(onDone).toHaveBeenCalled());
    expect(back.items('notes')).toHaveLength(0);
  });

  it('shows the translated error of a refused save, never the server detail', async () => {
    const back = createFakeBack();
    back.fail('POST', '/v1/notes', 422, 'validation_failed');
    await renderWithApp(<NoteEditor onDone={jest.fn()} />, { back });
    await fireEvent.changeText(screen.getByLabelText('Title'), 'x');
    await fireEvent.press(screen.getByRole('button', { name: 'Save' }));
    expect(await screen.findByText('Some fields are not valid.')).toBeTruthy();
  });

  it.each([
    ['creation', 'POST', '/v1/notes', undefined],
    ['change', 'PATCH', `/v1/notes/${ID}`, ID],
    ['deletion', 'DELETE', `/v1/notes/${ID}`, ID],
  ])('gives the support reference of a refused %s', async (_, method, path, id) => {
    const back = createFakeBack({ collections: { notes: makeItems(1, 'Note') } });
    back.fail(method, path, 409, 'conflict');
    await renderWithApp(<NoteEditor {...(id ? { id } : {})} onDone={jest.fn()} />, { back });
    if (method === 'DELETE') {
      await screen.findByDisplayValue('Note 1');
      await fireEvent.press(screen.getByRole('button', { name: 'Delete' }));
    } else {
      if (id) await screen.findByDisplayValue('Note 1');
      await fireEvent.changeText(screen.getByLabelText('Title'), 'x');
      await fireEvent.press(screen.getByRole('button', { name: 'Save' }));
    }
    expect(await screen.findByRole('alert')).toBeTruthy();
    expect(screen.getByText(/req-test/)).toBeTruthy();
  });

  it('reports a network failure', async () => {
    const back = createFakeBack();
    back.fetch = async () => {
      throw new TypeError('Network request failed');
    };
    await renderWithApp(<NoteEditor onDone={jest.fn()} />, { back });
    await fireEvent.changeText(screen.getByLabelText('Title'), 'x');
    await fireEvent.press(screen.getByRole('button', { name: 'Save' }));
    expect(await screen.findByText('Cannot connect. Check your network.')).toBeTruthy();
  });
});
