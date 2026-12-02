import { act, screen, waitFor } from '@testing-library/react';

import { notesTexts } from '@/features/notes/i18n';
import { createFakeBack, makeItems } from '@/lib/testing/fakeBack';
import { LANGUAGE_CASES, press, renderWithApp, THEME_CASES, type } from '@/lib/testing/render';

import { NoteEditor } from './NoteEditor';

const ID = '10000000-0000-4000-8000-000000000001';
const cases = LANGUAGE_CASES.flatMap((language) => THEME_CASES.map((theme) => ({ language, theme })));

describe.each(cases)('NoteEditor ($language, $theme)', ({ language, theme }) => {
  const texts = notesTexts[language];
  const save = language === 'fr' ? 'Enregistrer' : 'Save';

  it('refuses an empty title before any request, then creates the note', async () => {
    const onDone = vi.fn();
    const { back } = renderWithApp(<NoteEditor onDone={onDone} />, { language, theme });
    await press(screen.getByRole('button', { name: save }));
    expect(await screen.findByText(texts.form.titleRequired)).toBeTruthy();
    expect(back.calls).toHaveLength(0);
    await type(screen.getByLabelText(texts.form.title), { target: { value: 'Groceries' } });
    await type(screen.getByLabelText(texts.form.body), { target: { value: 'Milk' } });
    await press(screen.getByRole('button', { name: save }));
    await waitFor(() => expect(onDone).toHaveBeenCalled());
    expect(back.items('notes')[0]).toMatchObject({ title: 'Groceries', body: 'Milk' });
  });

  it('loads a note (loading, then success) and saves the change', async () => {
    const back = createFakeBack({ collections: { notes: makeItems(1, 'Note') } });
    back.delay(20);
    const onDone = vi.fn();
    renderWithApp(<NoteEditor id={ID} onDone={onDone} />, { back, language, theme });
    expect(screen.getByRole('status')).toBeTruthy();
    const title = await screen.findByDisplayValue('Note 1');
    await type(title, { target: { value: 'Renamed' } });
    await press(screen.getByRole('button', { name: save }));
    await waitFor(() => expect(onDone).toHaveBeenCalled());
    expect(back.items('notes')[0]?.title).toBe('Renamed');
  });

  it('shows the error state of a note that cannot be loaded', async () => {
    const back = createFakeBack();
    renderWithApp(<NoteEditor id={ID} onDone={vi.fn()} />, { back, language, theme });
    expect(await screen.findByRole('alert')).toBeTruthy();
    expect(screen.getByText(/req-test/)).toBeTruthy();
  });
});

describe('NoteEditor', () => {
  it('refuses a route parameter that is not a UUID, without a request', async () => {
    const { back } = renderWithApp(<NoteEditor id="../../etc" onDone={vi.fn()} />);
    expect(screen.getByRole('alert')).toBeTruthy();
    expect(back.calls).toHaveLength(0);
  });

  it.each(['save', 'delete'])('offers no other action, and no input, while the %s is under way (K2)', async (first) => {
    const back = createFakeBack({ collections: { notes: makeItems(1, 'Note') } });
    renderWithApp(<NoteEditor id={ID} onDone={vi.fn()} />, { back });
    await screen.findByDisplayValue('Note 1');
    back.onRequest = (request) => (request.method === 'GET' ? Promise.resolve() : new Promise(() => undefined));
    await press(screen.getByRole('button', { name: first === 'save' ? 'Save' : 'Delete' }));
    await waitFor(() => expect(screen.getByRole('button', { name: 'Save' })).toBeDisabled());
    expect(screen.getByRole('button', { name: 'Delete' })).toBeDisabled();
    expect(screen.getByLabelText('Title')).toHaveAttribute('readonly');
    expect(screen.getByLabelText('Content')).toHaveAttribute('readonly');
    await press(screen.getByRole('button', { name: first === 'save' ? 'Delete' : 'Save' }));
    expect(back.calls.filter((c) => c.method !== 'GET')).toHaveLength(1);
  });

  it('keeps the draft when the note changes elsewhere, says so, and loads the new version on request (R1-1)', async () => {
    const back = createFakeBack({ collections: { notes: makeItems(1, 'Note') } });
    const { queryClient } = renderWithApp(<NoteEditor id={ID} onDone={vi.fn()} />, { back });
    await type(await screen.findByDisplayValue('Note 1'), { target: { value: 'My unsaved draft' } });
    const stored = back.items('notes')[0];
    if (stored) Object.assign(stored, { title: 'Remote change', updatedAt: '2026-03-01T00:00:00Z' });
    await act(async () => {
      await queryClient.refetchQueries();
    });
    expect(await screen.findByText('This note was changed elsewhere. Saving replaces that version.')).toBeTruthy();
    expect(screen.getByLabelText('Title')).toHaveValue('My unsaved draft');
    await press(screen.getByRole('button', { name: 'Load the latest version' }));
    expect(screen.getByLabelText('Title')).toHaveValue('Remote change');
    expect(screen.queryByText('This note was changed elsewhere. Saving replaces that version.')).toBeNull();
  });

  it('keeps the draft when a refresh of the note fails, and through the new attempt (R2-1)', async () => {
    const back = createFakeBack({ collections: { notes: makeItems(1, 'Note') } });
    const { queryClient } = renderWithApp(<NoteEditor id={ID} onDone={vi.fn()} />, { back });
    await type(await screen.findByDisplayValue('Note 1'), { target: { value: 'My unsaved draft' } });
    back.fail('GET', `/v1/notes/${ID}`, 503, 'unavailable', 1);
    await act(async () => {
      await queryClient.refetchQueries();
    });
    expect(await screen.findByText('The service is unavailable for now.')).toBeTruthy();
    expect(screen.getByLabelText('Title')).toHaveValue('My unsaved draft');
    await press(screen.getByRole('button', { name: 'Try again' }));
    await waitFor(() => expect(screen.queryByText('The service is unavailable for now.')).toBeNull());
    expect(screen.getByLabelText('Title')).toHaveValue('My unsaved draft');
  });

  it('deletes the note', async () => {
    const back = createFakeBack({ collections: { notes: makeItems(1, 'Note') } });
    const onDone = vi.fn();
    renderWithApp(<NoteEditor id={ID} onDone={onDone} />, { back });
    await screen.findByDisplayValue('Note 1');
    await press(screen.getByRole('button', { name: 'Delete' }));
    await waitFor(() => expect(onDone).toHaveBeenCalled());
    expect(back.items('notes')).toHaveLength(0);
  });

  it('shows the translated error of a refused save, never the server detail', async () => {
    const back = createFakeBack();
    back.fail('POST', '/v1/notes', 422, 'validation_failed');
    renderWithApp(<NoteEditor onDone={vi.fn()} />, { back });
    await type(screen.getByLabelText('Title'), { target: { value: 'x' } });
    await press(screen.getByRole('button', { name: 'Save' }));
    expect(await screen.findByText('Some fields are not valid.')).toBeTruthy();
  });

  it.each([
    ['creation', 'POST', '/v1/notes', undefined],
    ['change', 'PATCH', `/v1/notes/${ID}`, ID],
    ['deletion', 'DELETE', `/v1/notes/${ID}`, ID],
  ])('gives the support reference of a refused %s', async (_, method, path, id) => {
    const back = createFakeBack({ collections: { notes: makeItems(1, 'Note') } });
    back.fail(method, path, 409, 'conflict');
    renderWithApp(<NoteEditor {...(id ? { id } : {})} onDone={vi.fn()} />, { back });
    if (method === 'DELETE') {
      await screen.findByDisplayValue('Note 1');
      await press(screen.getByRole('button', { name: 'Delete' }));
    } else {
      if (id) await screen.findByDisplayValue('Note 1');
      await type(screen.getByLabelText('Title'), { target: { value: 'x' } });
      await press(screen.getByRole('button', { name: 'Save' }));
    }
    expect(await screen.findByRole('alert')).toBeTruthy();
    expect(screen.getByText(/req-test/)).toBeTruthy();
  });

  it('reports a network failure', async () => {
    const back = createFakeBack();
    back.fetch = async () => {
      throw new TypeError('Network request failed');
    };
    renderWithApp(<NoteEditor onDone={vi.fn()} />, { back });
    await type(screen.getByLabelText('Title'), { target: { value: 'x' } });
    await press(screen.getByRole('button', { name: 'Save' }));
    expect(await screen.findByText('Cannot connect. Check your network.')).toBeTruthy();
  });
});
