import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:app/app/composition.dart';
import 'package:app/core/auth/authorization_agent.dart';
import 'package:app/core/auth/session.dart';
import 'package:app/features/account/presentation/profile_screen.dart';
import 'package:app/features/account/presentation/restoring_screen.dart';
import 'package:app/features/account/presentation/sign_in_screen.dart';

import '../../../support/app_fixture.dart';
import '../../../support/fakes.dart';
import '../../../support/pump.dart';
import '../data/account_repository_test.dart' show userJson;

void main() {
  for (final locale in locales) {
    for (final brightness in brightnesses) {
      final variant = '${locale.languageCode}, ${brightness.name}';

      testWidgets('sign-in screen: idle, running, refused ($variant)', (
        tester,
      ) async {
        final hold = Completer<AuthorizationOutcome>();
        final f = fakeSession(agent: _HeldAgent(hold.future));
        final session = f.session;
        await tester.runAsync(session.restore);
        await pumpScreen(
          tester,
          const SignInScreen(),
          overrides: compose(
            testConfig(),
            session: session,
            network: f.network,
          ),
          locale: locale,
          brightness: brightness,
        );
        final l10n = await textsOf(locale);
        expect(find.text(l10n.accountSignInButton), findsOneWidget);
        await expectAccessible(tester);
        await tester.tap(find.text(l10n.accountSignInButton));
        await settle(tester);
        expect(find.text(l10n.accountSignInProgress), findsOneWidget);
        hold.complete(const AuthorizationFailed('access_denied'));
        await settle(tester);
        expect(find.text(l10n.accountSignInFailed), findsOneWidget);
        await expectAccessible(tester);
        await finish(tester);
      });

      testWidgets('profile: loading, error, success ($variant)', (
        tester,
      ) async {
        final reply = Completer<Reply>();
        var calls = 0;
        final app = await signedInAppOf(
          tester,
          api: (_) => (calls += 1) == 1
              ? reply.future
              : Reply.json(200, userJson(roles: ['user', 'admin'])),
        );
        await pumpScreen(
          tester,
          const ProfileScreen(),
          overrides: app.overrides,
          locale: locale,
          brightness: brightness,
        );
        await tester.pump();
        final l10n = await textsOf(locale);
        expect(find.bySemanticsLabel(l10n.commonLoading), findsOneWidget);
        reply.complete(Reply.problem(503, 'unavailable', requestId: 'req-p'));
        await settle(tester);
        expect(find.text(l10n.commonErrorUnavailable), findsOneWidget);
        expect(find.textContaining('req-p'), findsOneWidget);
        await tester.tap(find.text(l10n.commonRetry));
        await settle(tester);
        expect(find.text(l10n.accountRoles('user, admin')), findsOneWidget);
        expect(find.text(l10n.accountDeleteButton), findsOneWidget);
        await expectAccessible(tester);
        await finish(tester);
      });

      testWidgets('profile of an account without role ($variant)', (
        tester,
      ) async {
        final app = await signedInAppOf(
          tester,
          api: (_) => Reply.json(200, userJson(roles: [])),
        );
        await pumpScreen(
          tester,
          const ProfileScreen(),
          overrides: app.overrides,
          locale: locale,
          brightness: brightness,
        );
        await settle(tester);
        expect(
          find.text((await textsOf(locale)).accountNoRole),
          findsOneWidget,
        );
        await finish(tester);
      });

      testWidgets('restoring screen ($variant)', (tester) async {
        await pumpScreen(
          tester,
          const RestoringScreen(),
          locale: locale,
          brightness: brightness,
        );
        await tester.pump();
        expect(
          find.bySemanticsLabel((await textsOf(locale)).accountRestoring),
          findsOneWidget,
        );
        await finish(tester);
      });
    }
  }

  testWidgets('account deletion asks for a confirmation, then deletes', (
    tester,
  ) async {
    final app = await signedInAppOf(
      tester,
      api: (r) =>
          r.method == 'DELETE' ? const Reply(204) : Reply.json(200, userJson()),
    );
    await pumpScreen(tester, const ProfileScreen(), overrides: app.overrides);
    await settle(tester);
    await tester.tap(find.text('Delete my account'));
    await settle(tester);
    expect(find.text('Delete your account?'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await settle(tester);
    expect(app.network.requests.where((r) => r.method == 'DELETE'), isEmpty);
    await tester.tap(find.text('Delete my account'));
    await settle(tester);
    await tester.tap(find.text('Delete for good'));
    await settle(tester);
    expect(
      app.network.requests.where((r) => r.method == 'DELETE').single.uri.path,
      '/v1/me',
    );
    expect(app.session.status, SessionStatus.signedOut);
    await finish(tester);
  });

  testWidgets('sign-out stays at hand while the profile loads or fails', (
    tester,
  ) async {
    for (final failing in [false, true]) {
      final reply = Completer<Reply>();
      final app = await signedInAppOf(tester, api: (_) => reply.future);
      await pumpScreen(tester, const ProfileScreen(), overrides: app.overrides);
      await tester.pump();
      expect(find.text('Sign out'), findsOneWidget);
      if (failing) {
        reply.complete(Reply.problem(503, 'unavailable'));
        await settle(tester);
        expect(find.text('Try again'), findsOneWidget);
      }
      await tapAndWait(tester, find.text('Sign out'));
      expect(app.session.status, SessionStatus.signedOut, reason: '$failing');
      // The request already sent ends, and the storage of the session is purged.
      if (!reply.isCompleted) reply.complete(Reply.json(200, userJson()));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 300)),
      );
      expect(app.store.values, isEmpty, reason: '$failing');
      await finish(tester);
    }
  });

  testWidgets('sign-out from the profile', (tester) async {
    final app = await signedInAppOf(
      tester,
      api: (_) => Reply.json(200, userJson()),
    );
    await pumpScreen(tester, const ProfileScreen(), overrides: app.overrides);
    await settle(tester);
    await tester.tap(find.text('Sign out'));
    await settle(tester);
    expect(app.session.status, SessionStatus.signedOut);
    await finish(tester);
  });
}

final class _HeldAgent implements AuthorizationAgent {
  _HeldAgent(this.outcome);

  final Future<AuthorizationOutcome> outcome;

  @override
  Future<AuthorizationOutcome> authorize(AuthorizationAsk ask) => outcome;
}
