// Scenario of the pair (CTR-5, AUT-5, PRV-1), run by `make e2e` against the
// back on API_BASE_URL and the development identity provider of
// infra/compose.yaml: the real app (screens, session, generated client,
// HTTP), the system browser replaced by FormBrowser, the secure storage by
// memory (the device keychain needs a simulator or a device). It signs in,
// creates a note, lists it, signs out (revocation checked at the provider),
// then a second user deletes its account.
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:app/app/app.dart';
import 'package:app/app/composition.dart';
import 'package:app/core/auth/oidc.dart';
import 'package:app/core/auth/session.dart';
import 'package:app/core/config/app_config.dart';
import 'package:app/core/logging/logger.dart';
import 'package:app/core/storage/secure_store.dart';

import 'support/form_browser.dart';

const user = String.fromEnvironment('E2E_USER', defaultValue: 'alice');
const password = String.fromEnvironment(
  'E2E_PASSWORD',
  defaultValue: 'dev-only-alice',
);
const secondUser = String.fromEnvironment(
  'E2E_SECOND_USER',
  defaultValue: 'bob',
);
// Second identity provider (AUT-8), set up by the caller: another issuer and
// public client, the same code. Skipped when absent.
const otherIssuer = String.fromEnvironment('E2E_OTHER_ISSUER');
const otherClient = String.fromEnvironment('E2E_OTHER_CLIENT');
const otherUser = String.fromEnvironment('E2E_OTHER_USER');
const otherPassword = String.fromEnvironment('E2E_OTHER_PASSWORD');
const secondPassword = String.fromEnvironment(
  'E2E_SECOND_PASSWORD',
  defaultValue: 'dev-only-bob',
);

final class MemoryStore implements SecureStore {
  final Map<String, String> values = {};

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async => values[key] = value;

  @override
  Future<void> delete(String key) async => values.remove(key);
}

void main() {
  final config = AppConfig.fromEnvironment();
  final logs = <String>[];

  setUpAll(() => HttpOverrides.global = null);
  tearDownAll(() {
    // Printed for the check of the logs (PRV-1) done by the caller too.
    for (final line in logs) {
      stdout.writeln('app-log: $line');
    }
  });

  ({Session session, MemoryStore store, OidcClient oidc}) build(
    String name,
    String secret,
  ) {
    final store = MemoryStore();
    final oidc = OidcClient(
      http: Dio(BaseOptions(validateStatus: (_) => true)),
    );
    final session = Session(
      config: config,
      agent: FormBrowser(user: name, password: secret),
      store: store,
      oidc: oidc,
      logger: AppLogger(logs.add),
    );
    return (session: session, store: store, oidc: oidc);
  }

  Future<void> run(WidgetTester tester, Future<void> Function() action) async {
    await tester.runAsync(() async {
      await action();
      await Future<void>.delayed(const Duration(milliseconds: 500));
    });
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  // The tree is removed, the connections still under way come back in real
  // time, then the idle timers of the HTTP clients run out.
  Future<void> finish(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(seconds: 2)),
    );
    await tester.pump(const Duration(seconds: 31));
  }

  Future<void> waitUntil(WidgetTester tester, bool Function() done) async {
    for (var i = 0; i < 60 && !done(); i++) {
      await run(tester, () async {});
    }
    expect(done(), isTrue);
  }

  Future<void> waitFor(WidgetTester tester, Finder finder) async {
    for (var i = 0; i < 60 && finder.evaluate().isEmpty; i++) {
      await run(tester, () async {});
    }
    expect(finder, findsWidgets);
  }

  testWidgets('sign-in, note created and listed, sign-out with revocation', (
    tester,
  ) async {
    final f = build(user, password);
    await tester.runAsync(f.session.restore);
    await tester.pumpWidget(
      ProviderScope(
        overrides: compose(
          config,
          session: f.session,
          logger: AppLogger(logs.add),
        ),
        retry: (_, _) => null,
        child: const App(),
      ),
    );
    await waitFor(tester, find.text('Sign in'));
    await run(tester, () async => tester.tap(find.text('Sign in')));
    await waitUntil(tester, () => f.session.status == SessionStatus.signedIn);
    expect(f.store.values[Session.storageKey], isNotNull);
    final refreshToken = Tokens.decode(f.store.values[Session.storageKey]!)!
        .refreshToken;
    // example:begin
    await waitFor(tester, find.text('My notes'));
    final title = 'Scenario ${DateTime.now().microsecondsSinceEpoch}';
    await run(tester, () async => tester.tap(find.text('New note').first));
    await waitFor(tester, find.text('Save'));
    await tester.enterText(
      find.descendant(
        of: find.bySemanticsLabel('Title'),
        matching: find.byType(EditableText),
      ),
      title,
    );
    await run(tester, () async => tester.tap(find.text('Save')));
    await waitFor(tester, find.text(title));
    // example:end
    await run(tester, () async => tester.tap(find.text('Profile').last));
    await waitFor(tester, find.text('Sign out'));
    // Rotation at the provider: a renewal gives a new refresh token.
    final rotated = await tester.runAsync(() async {
      final sent = await f.session.authorization();
      await f.session.renew(sent);
      return Tokens.decode(f.store.values[Session.storageKey]!)!.refreshToken;
    });
    expect(rotated, isNot(refreshToken));
    await run(tester, () async => tester.tap(find.text('Sign out')));
    await waitFor(tester, find.text('Sign in'));
    expect(f.store.values, isEmpty);
    // The revoked refresh token is refused by the provider.
    final refused = await tester.runAsync(() async {
      final endpoints = await f.oidc.discover(
        config.oidcIssuer,
        config.allowsAddress,
      );
      try {
        await f.oidc.refresh(
          endpoints,
          clientId: config.oidcClientId,
          refreshToken: rotated!,
        );
        return false;
      } on TokenRefused {
        return true;
      }
    });
    expect(refused, isTrue);
    await finish(tester);
  });

  testWidgets('a second user deletes its account (PRV-1)', (tester) async {
    final f = build(secondUser, secondPassword);
    await tester.runAsync(f.session.restore);
    await tester.pumpWidget(
      ProviderScope(
        overrides: compose(
          config,
          session: f.session,
          logger: AppLogger(logs.add),
        ),
        retry: (_, _) => null,
        child: const App(),
      ),
    );
    await waitFor(tester, find.text('Sign in'));
    await run(tester, () async => tester.tap(find.text('Sign in')));
    await waitFor(tester, find.text('Profile'));
    await run(tester, () async => tester.tap(find.text('Profile').last));
    await waitFor(tester, find.text('Delete my account'));
    await run(tester, () async => tester.tap(find.text('Delete my account')));
    await waitFor(tester, find.text('Delete for good'));
    await run(tester, () async => tester.tap(find.text('Delete for good')));
    await waitFor(tester, find.text('Sign in'));
    expect(f.session.status, SessionStatus.signedOut);
    expect(f.store.values, isEmpty);
    expect(find.textContaining('could not confirm'), findsNothing);
    await finish(tester);
  });

  test('switching provider is configuration only (AUT-8): sign-in, rotation and revocation at another issuer', () async {
    final other = AppConfig.parse({
      'APP_PROFILE': config.profile.name,
      'API_BASE_URL': config.apiBaseUrl.toString(),
      'OIDC_ISSUER': otherIssuer,
      'OIDC_CLIENT_ID': otherClient,
      'REDIRECT_SCHEME': config.redirectScheme,
    });
    final store = MemoryStore();
    final oidc = OidcClient(
      http: Dio(BaseOptions(validateStatus: (_) => true)),
    );
    final session = Session(
      config: other,
      agent: FormBrowser(user: otherUser, password: otherPassword),
      store: store,
      oidc: oidc,
      logger: AppLogger(logs.add),
    );
    await session.restore();
    expect(await session.signIn(), SignInResult.signedIn);
    final first = Tokens.decode(store.values[Session.storageKey]!)!;
    expect(await session.renew(await session.authorization()), isTrue);
    final rotated = Tokens.decode(store.values[Session.storageKey]!)!;
    expect(rotated.refreshToken, isNot(first.refreshToken));
    await session.signOut();
    expect(store.values, isEmpty);
    final endpoints = await oidc.discover(
      other.oidcIssuer,
      other.allowsAddress,
    );
    expect(endpoints.tokenEndpoint.toString(), startsWith(otherIssuer));
    await expectLater(
      oidc.refresh(
        endpoints,
        clientId: otherClient,
        refreshToken: rotated.refreshToken,
      ),
      throwsA(isA<TokenRefused>()),
    );
  }, skip: otherIssuer.isEmpty ? 'E2E_OTHER_ISSUER not given' : false);

  test('the logs hold no token nor personal data (PRV-1)', () {
    final all = logs.join('\n');
    for (final secret in [
      user,
      password,
      secondUser,
      secondPassword,
      'eyJ',
      'Bearer ',
    ]) {
      expect(all, isNot(contains(secret)), reason: secret);
    }
  });
}
