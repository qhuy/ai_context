import { render, screen } from '@testing-library/react';

import { type } from '@/lib/testing/events';

import { FormField } from './FormField';

describe('FormField', () => {
  it('is named by its label and reports each change', async () => {
    const onChange = vi.fn();
    render(<FormField id="title" label="Title" onChange={onChange} />);
    await type(screen.getByLabelText('Title'), { target: { value: 'abc' } });
    expect(onChange).toHaveBeenCalledTimes(1);
    expect(screen.getByLabelText('Title')).toHaveValue('abc');
    expect(screen.queryByRole('alert')).toBeNull();
  });

  it('announces its error, ties it to the field and marks the field invalid', () => {
    render(<FormField id="title" label="Title" error="Required" />);
    expect(screen.getByRole('alert')).toHaveTextContent('Required');
    expect(screen.getByLabelText('Title')).toHaveAttribute('aria-invalid', 'true');
    expect(screen.getByLabelText('Title')).toHaveAccessibleDescription('Required');
  });

  it('becomes a multi-line field', () => {
    render(<FormField id="body" label="Body" multiline defaultValue="x" />);
    expect(screen.getByLabelText('Body').tagName).toBe('TEXTAREA');
  });

  it('keeps a field at least 44 pixels high (UX-2)', () => {
    render(<FormField id="title" label="Title" />);
    expect(screen.getByLabelText('Title').className).toMatch(/\bh-11\b/);
  });
});
