import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:app/core/auth/oidc.dart';
import 'package:app/core/auth/token_vault.dart';

import '../../support/fakes.dart';

void main() {
  final tokens = Tokens(
    accessToken: 'a',
    refreshToken: 'r',
    expiresAt: DateTime.utc(2030),
  );

  test('writes, reads and erases in the order asked', () async {
    final store = MemoryStore();
    final vault = TokenVault(store, 'k');
    final writing = vault.write(tokens);
    final erasing = vault.erase();
    await Future.wait([writing, erasing]);
    expect(store.values, isEmpty);
    await vault.write(tokens);
    expect(await vault.read(), isA<StoredTokens>());
  });

  test(
    'a keychain that does not answer fails the write within the time given',
    () async {
      final store = MemoryStore()..hang = Completer<void>();
      final vault = TokenVault(
        store,
        'k',
        timeout: const Duration(milliseconds: 20),
      );
      await expectLater(vault.write(tokens), throwsA(isA<KeychainTimeout>()));
      store.hang!.complete();
      await pumpEventQueue();
      expect(
        store.values,
        isEmpty,
        reason: 'a refused session leaves nothing behind',
      );
    },
  );

  test(
    'erasing never fails; a refusal is told and the value overwritten',
    () async {
      final store = MemoryStore();
      final vault = TokenVault(store, 'k');
      await vault.write(tokens);
      store.failDeletes = true;
      var told = 0;
      vault.addListener(() => told += 1);
      await vault.erase();
      expect(vault.erasurePending, isTrue);
      expect(store.values['k'], '');
      expect(await vault.read(), isA<NoStoredSession>());
      store.failDeletes = false;
      await vault.erase();
      expect(vault.erasurePending, isFalse);
      expect(told, 2);
    },
  );

  test('a write that ends too late, then a refused removal: overwritten, told, erased again later', () async {
    final store = MemoryStore()..hang = Completer<void>();
    final vault = TokenVault(
      store,
      'k',
      timeout: const Duration(milliseconds: 20),
    );
    var told = 0;
    vault.addListener(() => told += 1);
    await expectLater(vault.write(tokens), throwsA(isA<KeychainTimeout>()));
    store.failDeletes = true;
    store.hang!.complete();
    await pumpEventQueue();
    expect(store.values['k'], '', reason: 'no token left on the device');
    expect(vault.erasurePending, isTrue);
    expect(told, 1);
    store.failDeletes = false;
    await vault.erase();
    expect(store.values, isEmpty);
    expect(vault.erasurePending, isFalse);
  });

  test('something stored that is not a session is unreadable', () async {
    final store = MemoryStore()..values['k'] = '{"x":1}';
    expect(await TokenVault(store, 'k').read(), isA<UnreadableSession>());
  });
}
