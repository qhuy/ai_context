import { z } from 'zod';

// Form of a note (bounds of the contract: NoteCreate, NoteUpdate). Messages are
// translation keys of the notes namespace.
export const NOTE_TITLE_MAX = 200;
export const NOTE_BODY_MAX = 10_000;

export const noteSchema = z.object({
  title: z
    .string()
    .trim()
    .min(1, { message: 'form.titleRequired' })
    .max(NOTE_TITLE_MAX, { message: 'form.titleTooLong' }),
  body: z.string().max(NOTE_BODY_MAX, { message: 'form.bodyTooLong' }),
});

export type NoteInput = z.infer<typeof noteSchema>;

// Identifier received from a route or a deep link: a UUID, nothing else.
export const noteIdSchema = z.uuid();
