import { fireEvent, render, screen } from '@testing-library/react-native';

import { FormField } from './FormField';

describe('FormField', () => {
  it('is named by its label and reports each change', async () => {
    const onChangeText = jest.fn();
    await render(<FormField id="title" label="Title" value="" onChangeText={onChangeText} />);
    await fireEvent.changeText(screen.getByLabelText('Title'), 'abc');
    expect(onChangeText).toHaveBeenCalledWith('abc');
    expect(screen.queryByRole('alert')).toBeNull();
  });

  it('announces its error and marks the field invalid', async () => {
    await render(<FormField id="title" label="Title" value="" onChangeText={jest.fn()} error="Required" />);
    expect(screen.getByRole('alert')).toBeTruthy();
    expect(screen.getByText('Required')).toBeTruthy();
    expect(screen.getByLabelText('Title').props['aria-invalid']).toBe(true);
  });

  it('becomes a multi-line field', async () => {
    await render(<FormField id="body" label="Body" value="x" onChangeText={jest.fn()} multiline />);
    expect(screen.getByLabelText('Body').props.multiline).toBe(true);
  });
});
