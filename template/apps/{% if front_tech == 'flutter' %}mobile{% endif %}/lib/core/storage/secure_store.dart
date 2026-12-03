import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Secure storage of the device (Keychain on iOS, Keystore on Android): the
/// only place a token is kept (rule tech-flutter.md, MASVS-STORAGE-1). The
/// plugin is wrapped here so that replacing it touches no feature.
abstract interface class SecureStore {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);
}

/// [SecureStore] backed by `flutter_secure_storage`: readable once the device
/// has been unlocked, never restored on another device (iOS), in the encrypted
/// storage of the Keystore (Android; the automatic backup is disabled in the
/// manifest).
final class DeviceSecureStore implements SecureStore {
  DeviceSecureStore([FlutterSecureStorage? storage])
    : _storage = storage ?? const FlutterSecureStorage(iOptions: iosOptions);

  static const IOSOptions iosOptions = IOSOptions(
    accessibility: KeychainAccessibility.unlocked_this_device,
    synchronizable: false,
  );

  final FlutterSecureStorage _storage;

  @override
  Future<String?> read(String key) => _storage.read(key: key);

  @override
  Future<void> write(String key, String value) =>
      _storage.write(key: key, value: value);

  @override
  Future<void> delete(String key) => _storage.delete(key: key);
}
