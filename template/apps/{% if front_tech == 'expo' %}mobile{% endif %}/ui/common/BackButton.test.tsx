import { fireEvent, render, screen } from '@testing-library/react-native';

import { BackButton } from './BackButton';

it('is a named button that goes back', async () => {
  const onPress = jest.fn();
  await render(<BackButton label="Back" onPress={onPress} />);
  await fireEvent.press(screen.getByRole('button', { name: 'Back' }));
  expect(onPress).toHaveBeenCalledTimes(1);
});
