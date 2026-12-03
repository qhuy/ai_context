import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:app/core/api/api_error.dart';
import 'package:app/core/auth/authorization_agent.dart';
import 'package:app/core/auth/oidc.dart';
import 'package:app/core/auth/session.dart';

import '../../support/fakes.dart';

void main() {
  Future<
    ({
      Session session,
      FakeNetwork network,
      FakeProvider provider,
      MemoryStore store,
      FakeAgent agent,
      List<String> logs,
    })
  >
  signedIn({DateTime Function()? now}) async {
    final f = fakeSession(now: now);
    await f.session.restore();
    expect(await f.session.signIn(), SignInResult.signedIn);
    return f;
  }

  test('starts restoring, then signed out without a stored session', () async {
    final f = fakeSession();
    expect(f.session.status, SessionStatus.restoring);
    await f.session.restore();
    expect(f.session.status, SessionStatus.signedOut);
    expect(await f.session.authorization(), isNull);
  });

  test('restores the session kept in the secure storage', () async {
    final first = await signedIn();
    final f = fakeSession();
    f.store.values.addAll(first.store.values);
    await f.session.restore();
    expect(f.session.status, SessionStatus.signedIn);
    expect(await f.session.authorization(), 'Bearer access-0');
  });

  test('erases what is stored but is not a session', () async {
    final f = fakeSession();
    f.store.values[Session.storageKey] = 'garbage';
    await f.session.restore();
    expect(f.session.status, SessionStatus.signedOut);
    expect(f.store.values, isEmpty);
  });

  test('an unreadable keychain signs out without failing', () async {
    final f = fakeSession()..store.failReads = true;
    await f.session.restore();
    expect(f.session.status, SessionStatus.signedOut);
  });

  test('signs in by Authorization Code + PKCE in the system browser; tokens in the secure storage only', () async {
    final f = await signedIn();
    final ask = f.agent.asks.single;
    expect(
      ask.authorizationEndpoint.toString(),
      '$issuer/protocol/openid-connect/auth',
    );
    expect(ask.redirectUri, 'com.example.app://auth/callback');
    expect(ask.scopes, ['openid']);
    expect(ask.nonce, f.provider.nonce);
    expect(f.session.status, SessionStatus.signedIn);
    expect(f.store.values[Session.storageKey], contains('refresh-0'));
    expect(f.logs.join('\n'), isNot(contains('access-0')));
  });

  test('a cancelled sign-in changes nothing', () async {
    final f = fakeSession()..agent.outcome = const AuthorizationCancelled();
    await f.session.restore();
    expect(await f.session.signIn(), SignInResult.cancelled);
    expect(f.session.status, SessionStatus.signedOut);
    expect(f.provider.exchanges, 0);
  });

  test('a failed authorization is a sign-in error', () async {
    final f = fakeSession()
      ..agent.outcome = const AuthorizationFailed('access_denied');
    await f.session.restore();
    await expectLater(f.session.signIn(), throwsA(isA<SignInError>()));
    expect(f.session.status, SessionStatus.signedOut);
  });

  test(
    'a session the device refuses to keep is revoked and not opened',
    () async {
      final f = fakeSession();
      await f.session.restore();
      f.store.failWrites = true;
      await expectLater(
        f.session.signIn(),
        throwsA(
          isA<SignInError>().having((e) => e.reason, 'reason', 'storage'),
        ),
      );
      expect(f.provider.revoked, ['refresh-0']);
      expect(f.session.status, SessionStatus.signedOut);
    },
  );

  test(
    'an unreachable provider fails the sign-in without opening the browser',
    () async {
      final f = fakeSession();
      await f.session.restore();
      f.provider.unreachable = true;
      await expectLater(
        f.session.signIn(),
        throwsA(isA<ProviderUnavailable>()),
      );
      expect(f.agent.asks, isEmpty);
    },
  );

  test('refreshes once, shared by concurrent requests, before the access token expires', () async {
    var clock = DateTime.now().toUtc();
    final f = await signedIn(now: () => clock);
    clock = clock.add(const Duration(minutes: 5));
    f.provider.holdRefresh = Completer<void>();
    final waiting = [for (var i = 0; i < 5; i++) f.session.authorization()];
    await pumpEventQueue();
    f.provider.holdRefresh!.complete();
    final headers = await Future.wait(waiting);
    expect(f.provider.refreshes, 1);
    expect(headers.toSet(), {'Bearer access-1'});
    expect(f.store.values[Session.storageKey], contains('refresh-1'));
  });

  test('on a 401: a request sent with an older token is replayed without a new refresh', () async {
    final f = await signedIn();
    expect(await f.session.renew('Bearer access-0'), isTrue);
    expect(f.provider.refreshes, 1);
    expect(await f.session.renew('Bearer access-0'), isTrue);
    expect(f.provider.refreshes, 1);
  });

  test('a refused refresh signs out and purges (rule stack-auth.md)', () async {
    final f = await signedIn();
    f.provider.refuseRefresh = 'invalid_grant';
    expect(await f.session.renew('Bearer access-0'), isFalse);
    expect(f.session.status, SessionStatus.signedOut);
    expect(f.store.values, isEmpty);
    expect(f.logs, contains('refresh_failed code=invalid_grant'));
  });

  test('a refresh without rotation signs out and purges', () async {
    final f = await signedIn();
    f.provider.rotate = false;
    expect(await f.session.renew('Bearer access-0'), isFalse);
    expect(f.session.status, SessionStatus.signedOut);
    expect(f.store.values, isEmpty);
  });

  test(
    'an unreachable provider keeps the session: the screen offers to try again',
    () async {
      final f = await signedIn();
      f.provider.unreachable = true;
      expect(await f.session.renew('Bearer access-0'), isFalse);
      expect(f.session.status, SessionStatus.signedIn);
      expect(f.store.values, isNotEmpty);
    },
  );

  test(
    'a refresh that ends after the sign-out is revoked, never kept',
    () async {
      final f = await signedIn();
      f.provider.holdRefresh = Completer<void>();
      final renewing = f.session.renew('Bearer access-0');
      await pumpEventQueue();
      await f.session.signOut();
      f.provider.holdRefresh!.complete();
      expect(await renewing, isFalse);
      expect(f.provider.revoked, containsAll(['refresh-0', 'refresh-1']));
      expect(f.store.values, isEmpty);
      expect(f.session.status, SessionStatus.signedOut);
    },
  );

  test('revokes the refresh token on sign-out, then purges', () async {
    final f = await signedIn();
    final epoch = f.session.generation;
    await f.session.signOut();
    expect(f.provider.revoked, ['refresh-0']);
    expect(f.store.values, isEmpty);
    expect(f.session.status, SessionStatus.signedOut);
    expect(f.session.generation, greaterThan(epoch));
    expect(await f.session.authorization(), isNull);
  });

  test('signs out at once even when the provider cannot revoke', () async {
    final f = await signedIn();
    f.provider.unreachable = true;
    await f.session.signOut();
    expect(f.session.status, SessionStatus.signedOut);
    expect(f.store.values, isEmpty);
  });

  test('a device that refuses to erase is told, and asked again', () async {
    final f = await signedIn();
    f.store.failDeletes = true;
    await f.session.signOut();
    expect(f.session.status, SessionStatus.signedOut);
    expect(f.session.purgePending, isTrue);
    expect(f.store.values[Session.storageKey], '');
    expect(await f.session.retryPurge(), isFalse);
    f.store.failDeletes = false;
    expect(await f.session.retryPurge(), isTrue);
    expect(f.session.purgePending, isFalse);
  });

  test(
    'while the account deletion holds, only DELETE /v1/me goes through',
    () async {
      final f = await signedIn();
      final release = await f.session.hold();
      expect(
        () => f.session.check(RequestOptions(path: '/v1/notes', method: 'GET')),
        throwsA(isA<ApiError>()),
      );
      f.session.check(
        RequestOptions(
          baseUrl: 'https://api.example.test',
          path: '/v1/me',
          method: 'DELETE',
        ),
      );
      release();
      f.session.check(RequestOptions(path: '/v1/notes', method: 'GET'));
    },
  );

  test(
    'the deletion waits for the requests already sent, a bounded time',
    () async {
      final f = await signedIn();
      final slow = Completer<void>();
      unawaited(f.session.track(slow.future));
      var held = false;
      unawaited(f.session.hold().then((_) => held = true));
      await pumpEventQueue();
      expect(held, isFalse);
      slow.complete();
      await pumpEventQueue();
      expect(held, isTrue);
    },
  );

  test(
    'an authorization code the provider refuses is a sign-in error',
    () async {
      final f = fakeSession();
      await f.session.restore();
      f.provider.refuseCode = 'invalid_grant';
      await expectLater(
        f.session.signIn(),
        throwsA(
          isA<SignInError>().having((e) => e.reason, 'reason', 'code_refused'),
        ),
      );
      expect(f.session.status, SessionStatus.signedOut);
    },
  );

  test('switching provider is configuration only (AUT-8): the same code signs in, refreshes and revokes at two issuers', () async {
    for (final (issuerUrl, client) in [
      ('https://id.one.test/realms/app', 'app'),
      ('https://auth.two.test/tenant', 'mobile-client'),
    ]) {
      final provider = FakeProvider(base: issuerUrl, client: client);
      final network = FakeNetwork(
        (r) => provider.handle(r) ?? const Reply(404),
      );
      final session = Session(
        config: testConfig(oidcIssuer: issuerUrl, client: client),
        agent: FakeAgent(),
        store: MemoryStore(),
        oidc: OidcClient(
          http: Dio(BaseOptions(validateStatus: (_) => true))
            ..httpClientAdapter = network,
        ),
        nonce: () => provider.nonce,
      );
      await session.restore();
      expect(await session.signIn(), SignInResult.signedIn);
      expect(await session.renew(await session.authorization()), isTrue);
      await session.signOut();
      expect(provider.refreshes, 1);
      expect(provider.revoked, hasLength(1));
      expect(
        network.requests.every((r) => r.uri.toString().startsWith(issuerUrl)),
        isTrue,
      );
      expect(
        network.requests
            .where((r) => r.method == 'POST')
            .every((r) => r.form['client_id'] == client),
        isTrue,
      );
    }
  });

  test('a session kept for another provider is erased at start-up, never sent to the new one', () async {
    const issuerA = 'https://id.one.test/realms/app';
    const issuerB = 'https://auth.two.test/tenant';
    final store = MemoryStore();
    Session sessionFor(
      String issuer,
      String client,
      FakeNetwork network,
      FakeProvider provider,
    ) => Session(
      config: testConfig(oidcIssuer: issuer, client: client),
      agent: FakeAgent(),
      store: store,
      oidc: OidcClient(
        http: Dio(BaseOptions(validateStatus: (_) => true))
          ..httpClientAdapter = network,
      ),
      nonce: () => provider.nonce,
    );
    final providerA = FakeProvider(base: issuerA, client: 'app');
    final networkA = FakeNetwork(
      (r) => providerA.handle(r) ?? const Reply(404),
    );
    final first = sessionFor(issuerA, 'app', networkA, providerA);
    await first.restore();
    expect(await first.signIn(), SignInResult.signedIn);
    expect(store.values, isNotEmpty);
    // The same storage, after an update of the app to provider B.
    final providerB = FakeProvider(base: issuerB, client: 'mobile-client');
    final networkB = FakeNetwork(
      (r) => providerB.handle(r) ?? const Reply(404),
    );
    final second = sessionFor(issuerB, 'mobile-client', networkB, providerB);
    await second.restore();
    expect(second.status, SessionStatus.signedOut);
    expect(store.values, isEmpty);
    expect(networkB.requests, isEmpty);
    // The same client of the same provider keeps its session.
    final again = sessionFor(issuerA, 'app', networkA, providerA);
    await again.restore();
    expect(again.status, SessionStatus.signedOut);
    expect(await again.signIn(), SignInResult.signedIn);
    final kept = sessionFor(issuerA, 'app', networkA, providerA);
    await kept.restore();
    expect(kept.status, SessionStatus.signedIn);
  });

  test('a session kept without its provider (earlier version) is erased at start-up', () async {
    final store = MemoryStore();
    await store.write(
      'auth.tokens',
      Tokens(
        accessToken: 'access-old',
        refreshToken: 'refresh-old',
        expiresAt: DateTime.now().add(const Duration(hours: 1)),
      ).encode(),
    );
    final network = FakeNetwork((_) => const Reply(404));
    final session = Session(
      config: testConfig(),
      agent: FakeAgent(),
      store: store,
      oidc: OidcClient(http: Dio()..httpClientAdapter = network),
    );
    await session.restore();
    expect(session.status, SessionStatus.signedOut);
    expect(store.values, isEmpty);
    expect(network.requests, isEmpty);
  });
}
