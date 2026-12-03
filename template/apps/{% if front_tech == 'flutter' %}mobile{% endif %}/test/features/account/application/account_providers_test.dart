import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:app/core/api/api_error.dart';
import 'package:app/core/auth/authorization_agent.dart';
import 'package:app/core/auth/oidc.dart';
import 'package:app/core/auth/session.dart';
import 'package:app/features/account/application/account_providers.dart';
import 'package:app/app/composition.dart';

import '../../../support/app_fixture.dart';
import '../../../support/fakes.dart';
import '../data/account_repository_test.dart' show userJson;

void main() {
  test('the profile of one session', () async {
    final app = await signedInApp(api: (_) => Reply.json(200, userJson()));
    final container = containerOf(app.overrides);
    addTearDown(container.dispose);
    final sub = container.listen(profileProvider(0), (_, _) {});
    addTearDown(sub.close);
    expect((await container.read(profileProvider(0).future)).roles, ['user']);
  });

  test('signs in and out through the session', () async {
    final f = fakeSession();
    await f.session.restore();
    final container = containerOf(
      compose(testConfig(), session: f.session, network: f.network),
    );
    addTearDown(container.dispose);
    final controller = container.read(accountActionProvider.notifier);
    await controller.signIn();
    expect(f.session.status, SessionStatus.signedIn);
    expect(container.read(accountActionProvider), isA<AccountIdle>());
    await controller.signOut();
    expect(f.session.status, SessionStatus.signedOut);
    expect(f.provider.revoked, ['refresh-0']);
  });

  test('a failed sign-in is told: refused, or provider unreachable', () async {
    final f = fakeSession()
      ..agent.outcome = const AuthorizationFailed('access_denied');
    await f.session.restore();
    final container = containerOf(
      compose(testConfig(), session: f.session, network: f.network),
    );
    addTearDown(container.dispose);
    final controller = container.read(accountActionProvider.notifier);
    await controller.signIn();
    expect(
      container.read(accountActionProvider),
      isA<AccountFailed>().having((a) => a.error, 'e', isA<SignInError>()),
    );
    final g = fakeSession();
    await g.session.restore();
    g.provider.unreachable = true;
    final other = containerOf(
      compose(testConfig(), session: g.session, network: g.network),
    );
    addTearDown(other.dispose);
    await other.read(accountActionProvider.notifier).signIn();
    expect(
      other.read(accountActionProvider),
      isA<AccountFailed>().having(
        (a) => a.error,
        'e',
        isA<ProviderUnavailable>(),
      ),
    );
  });

  test(
    'deletes the account (PRV-1): DELETE /v1/me, then revocation and purge',
    () async {
      final app = await signedInApp(api: (_) => const Reply(204));
      final container = containerOf(app.overrides);
      addTearDown(container.dispose);
      await container.read(accountActionProvider.notifier).deleteAccount();
      expect(
        app.network.requests.where((r) => r.uri.path == '/v1/me').single.method,
        'DELETE',
      );
      expect(app.session.status, SessionStatus.signedOut);
      expect(app.store.values, isEmpty);
      expect(app.provider.revoked, ['refresh-0']);
      expect(container.read(accountActionProvider), isA<AccountIdle>());
    },
  );

  test('during the deletion every other request is refused, then the account is not re-created', () async {
    final gate = Completer<Reply>();
    final app = await signedInApp(
      api: (r) =>
          r.method == 'DELETE' ? gate.future : Reply.json(200, userJson()),
    );
    final container = containerOf(app.overrides);
    addTearDown(container.dispose);
    final deleting = container
        .read(accountActionProvider.notifier)
        .deleteAccount();
    await pumpEventQueue();
    final sub = container.listen(profileProvider(0), (_, _) {});
    addTearDown(sub.close);
    await expectLater(
      container.read(profileProvider(0).future),
      throwsA(isA<ApiError>()),
    );
    gate.complete(const Reply(204));
    await deleting;
    expect(
      app.network.requests.where(
        (r) => r.uri.path == '/v1/me' && r.method == 'GET',
      ),
      isEmpty,
    );
  });

  test(
    'a refused deletion (4xx) keeps the session and tells the error',
    () async {
      final app = await signedInApp(
        api: (_) => Reply.problem(403, 'forbidden', requestId: 'req-403'),
      );
      final container = containerOf(app.overrides);
      addTearDown(container.dispose);
      await container.read(accountActionProvider.notifier).deleteAccount();
      expect(app.session.status, SessionStatus.signedIn);
      expect(container.read(accountActionProvider), isA<AccountFailed>());
      await container.read(accountActionProvider.notifier).signOut();
    },
  );

  test('a deletion whose result is unknown ends the session without reading anything', () async {
    final app = await signedInApp(
      api: (_) => Reply.problem(503, 'unavailable'),
    );
    final container = containerOf(app.overrides);
    addTearDown(container.dispose);
    await container.read(accountActionProvider.notifier).deleteAccount();
    expect(app.session.status, SessionStatus.signedOut);
    expect(
      container.read(accountActionProvider),
      isA<AccountDeletionUnknown>(),
    );
    expect(app.store.values, isEmpty);
  });

  test(
    'requests already sent that do not end in time: the deletion is not sent',
    () async {
      final slow = Completer<Reply>();
      final app = await signedInApp(
        api: (r) => r.method == 'GET' ? slow.future : const Reply(204),
      );
      final container = containerOf(app.overrides);
      addTearDown(container.dispose);
      final sub = container.listen(profileProvider(0), (_, _) {});
      addTearDown(sub.close);
      await pumpEventQueue();
      final deleting = container
          .read(accountActionProvider.notifier)
          .deleteAccount();
      await Future<void>.delayed(const Duration(seconds: 11));
      await deleting;
      expect(container.read(accountActionProvider), isA<AccountFailed>());
      expect(app.network.requests.where((r) => r.method == 'DELETE'), isEmpty);
      expect(app.session.status, SessionStatus.signedIn);
      slow.complete(Reply.json(200, userJson()));
    },
    timeout: const Timeout(Duration(seconds: 30)),
  );

  test('a device that kept the ended session is asked again', () async {
    final app = await signedInApp();
    final container = containerOf(app.overrides);
    addTearDown(container.dispose);
    app.store.failDeletes = true;
    await container.read(accountActionProvider.notifier).signOut();
    expect(app.session.purgePending, isTrue);
    app.store.failDeletes = false;
    await container.read(accountActionProvider.notifier).retryPurge();
    expect(app.session.purgePending, isFalse);
  });

  test(
    'a refused authorization code is told, and the sign-in can be tried again',
    () async {
      final f = fakeSession();
      await f.session.restore();
      final container = containerOf(
        compose(testConfig(), session: f.session, network: f.network),
      );
      addTearDown(container.dispose);
      f.provider.refuseCode = 'invalid_grant';
      final controller = container.read(accountActionProvider.notifier);
      await controller.signIn();
      expect(container.read(accountActionProvider), isA<AccountFailed>());
      f.provider.refuseCode = null;
      await controller.signIn();
      expect(f.session.status, SessionStatus.signedIn);
    },
  );

  test('leaving the profile cancels its read', () async {
    final held = Completer<Reply>();
    final app = await signedInApp(api: (_) => held.future);
    final container = containerOf(app.overrides);
    addTearDown(container.dispose);
    final sub = container.listen(profileProvider(0), (_, _) {});
    await Future<void>.delayed(const Duration(milliseconds: 50));
    sub.close();
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(app.network.cancelled.map((u) => u.path), ['/v1/me']);
    held.complete(Reply.json(200, userJson()));
  });
}
