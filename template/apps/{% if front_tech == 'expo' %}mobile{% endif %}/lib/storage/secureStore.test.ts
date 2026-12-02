import * as SecureStore from 'expo-secure-store';

import { createSecureStorage } from './secureStore';

// The real adapter; only the native module is replaced. The protection applied by
// the device itself is not proven here.
jest.mock('expo-secure-store', () => ({
  WHEN_UNLOCKED_THIS_DEVICE_ONLY: 'when-unlocked-this-device-only',
  getItemAsync: jest.fn(async () => 'v'),
  setItemAsync: jest.fn(async () => undefined),
  deleteItemAsync: jest.fn(async () => undefined),
}));

it('reads, writes and removes with the key bound to this device and to its unlocked state', async () => {
  const options = { keychainAccessible: 'when-unlocked-this-device-only' };
  const storage = createSecureStorage();
  await expect(storage.get('k')).resolves.toBe('v');
  await storage.set('k', 'secret');
  await storage.remove('k');
  expect(SecureStore.getItemAsync).toHaveBeenCalledWith('k', options);
  expect(SecureStore.setItemAsync).toHaveBeenCalledWith('k', 'secret', options);
  expect(SecureStore.deleteItemAsync).toHaveBeenCalledWith('k', options);
});
