import { noteIdSchema, noteSchema } from './noteSchema';

describe('noteSchema', () => {
  it('accepts a note within the bounds of the contract', () => {
    expect(noteSchema.parse({ title: '  Title ', body: '' })).toEqual({ title: 'Title', body: '' });
  });

  it.each([
    [{ title: '   ', body: '' }, 'form.titleRequired'],
    [{ title: 'x'.repeat(201), body: '' }, 'form.titleTooLong'],
    [{ title: 'ok', body: 'x'.repeat(10_001) }, 'form.bodyTooLong'],
  ])('refuses %j', (input, message) => {
    const result = noteSchema.safeParse(input);
    expect(result.success).toBe(false);
    expect(result.error?.issues[0]?.message).toBe(message);
  });

  it('accepts only a UUID as an identifier', () => {
    expect(noteIdSchema.safeParse('10000000-0000-4000-8000-000000000001').success).toBe(true);
    expect(noteIdSchema.safeParse('1 OR 1=1').success).toBe(false);
  });
});
