import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:app/core/storage/secure_store.dart';

final class MockStorage extends Mock implements FlutterSecureStorage {}

void main() {
  test('keychain readable once the device is unlocked, never synchronised to another device (MASVS-STORAGE-1)', () {
    expect(
      DeviceSecureStore.iosOptions.accessibility,
      KeychainAccessibility.unlocked_this_device,
    );
    expect(DeviceSecureStore.iosOptions.synchronizable, isFalse);
  });

  test('reads, writes and deletes through the plugin', () async {
    final storage = MockStorage();
    when(() => storage.read(key: 'k')).thenAnswer((_) async => 'v');
    when(() => storage.write(key: 'k', value: 'v')).thenAnswer((_) async {});
    when(() => storage.delete(key: 'k')).thenAnswer((_) async {});
    final store = DeviceSecureStore(storage);
    expect(await store.read('k'), 'v');
    await store.write('k', 'v');
    await store.delete('k');
    verify(() => storage.delete(key: 'k')).called(1);
  });
}
