import * as SecureStore from 'expo-secure-store';

// Secure storage of the device (Keychain on iOS, Keystore on Android): the only
// place where a token is written (rule tech-expo.md). Never AsyncStorage.
export interface SecureStorage {
  get(key: string): Promise<string | null>;
  set(key: string, value: string): Promise<void>;
  remove(key: string): Promise<void>;
}

const OPTIONS: SecureStore.SecureStoreOptions = {
  // Readable only once the device has been unlocked, never restored to another device.
  keychainAccessible: SecureStore.WHEN_UNLOCKED_THIS_DEVICE_ONLY,
};

export function createSecureStorage(): SecureStorage {
  return {
    get: (key) => SecureStore.getItemAsync(key, OPTIONS),
    set: (key, value) => SecureStore.setItemAsync(key, value, OPTIONS),
    remove: (key) => SecureStore.deleteItemAsync(key, OPTIONS),
  };
}
