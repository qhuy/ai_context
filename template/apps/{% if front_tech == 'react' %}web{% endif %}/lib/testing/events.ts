import { act, fireEvent } from '@testing-library/react';

// A click, then everything it starts (state updates, microtasks) has run, as after a
// real click: the next step of a test sees what the user would see.
export async function press(element: Element) {
  await act(async () => {
    fireEvent.click(element);
  });
}

// Replaces the value of a field, as typing would, then lets the form react.
export async function type(element: Element, value: { target: { value: string } }) {
  await act(async () => {
    fireEvent.change(element, value);
  });
}
