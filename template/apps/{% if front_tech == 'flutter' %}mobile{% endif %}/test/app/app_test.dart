import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:app/app/app.dart';
import 'package:app/app/composition.dart';
import 'package:app/app/router.dart';
import 'package:app/core/auth/session.dart';

import '../features/account/data/account_repository_test.dart' show userJson;
import '../support/app_fixture.dart';
import '../support/fakes.dart';
import '../support/pump.dart';

// A note as the back returns it (kept by remove-example: plain data).
Map<String, Object?> _note() => {
  'id': '0b8f2c1e-1a2b-4c3d-8e9f-0a1b2c3d4e5f',
  'title': 'Groceries',
  'body': 'Milk',
  'createdAt': '2026-11-01T10:00:00Z',
  'updatedAt': '2026-11-02T10:00:00Z',
};

void main() {
  test('public zone, authenticated zone, restoring', () {
    expect(redirectFor(SessionStatus.restoring, '/notes'), '/');
    expect(redirectFor(SessionStatus.restoring, '/'), isNull);
    expect(redirectFor(SessionStatus.signedOut, '/notes'), '/sign-in');
    expect(redirectFor(SessionStatus.signedOut, '/profile'), '/sign-in');
    expect(redirectFor(SessionStatus.signedOut, '/sign-in'), isNull);
    expect(redirectFor(SessionStatus.signedIn, '/sign-in'), homePath);
    expect(redirectFor(SessionStatus.signedIn, '/'), homePath);
    expect(redirectFor(SessionStatus.signedIn, '/profile'), isNull);
  });

  Future<void> pumpApp(WidgetTester tester, List<Object> overrides) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: overrides.cast(),
        retry: (_, _) => null,
        child: const App(),
      ),
    );
    await settle(tester);
  }

  testWidgets(
    'signed out: the sign-in screen; signed in: the notes, then the profile',
    (tester) async {
      final f = fakeSession(
        api: (r) => r.uri.path == '/v1/me'
            ? Reply.json(200, userJson())
            : Reply.json(200, pageJson([_note()])),
      );
      await tester.runAsync(f.session.restore);
      await pumpApp(
        tester,
        compose(testConfig(), session: f.session, network: f.network),
      );
      expect(find.text('Welcome'), findsOneWidget);
      await tapAndWait(tester, find.text('Sign in'));
      // example:begin
      expect(find.text('My notes'), findsOneWidget);
      expect(find.text('Groceries'), findsOneWidget);
      // The profile is read when its screen opens, not before (PRF-4).
      expect(f.network.requests.where((r) => r.uri.path == '/v1/me'), isEmpty);
      // example:end
      await tapAndWait(tester, find.text('Profile').last);
      expect(find.text('Sign out'), findsOneWidget);
      await tapAndWait(tester, find.text('Sign out'));
      expect(find.text('Welcome'), findsOneWidget);
      await finish(tester);
    },
  );

  testWidgets(
    'a deletion whose result is unknown, a session the device kept: both are told',
    (tester) async {
      final app = await signedInAppOf(
        tester,
        api: (r) => r.method == 'DELETE'
            ? Reply.problem(500, 'internal_error')
            : Reply.json(200, userJson()),
      );
      app.store.failDeletes = true;
      await pumpApp(tester, app.overrides);
      await tapAndWait(tester, find.text('Profile').last);
      await tapAndWait(tester, find.text('Delete my account'));
      await tapAndWait(tester, find.text('Delete for good'));
      expect(find.text('Welcome'), findsOneWidget);
      expect(
        find.textContaining('could not confirm the deletion'),
        findsOneWidget,
      );
      expect(find.text('Your session is still on this device'), findsOneWidget);
      app.store.failDeletes = false;
      await tapAndWait(tester, find.text('Erase it now'));
      expect(find.text('Your session is still on this device'), findsNothing);
      await finish(tester);
    },
  );

  testWidgets('a stored session opens on the notes', (tester) async {
    final first = await signedInAppOf(
      tester,
      api: (_) => Reply.json(200, pageJson([])),
    );
    final f = fakeSession(api: (_) => Reply.json(200, pageJson([])));
    f.store.values.addAll(first.store.values);
    await pumpApp(
      tester,
      compose(testConfig(), session: f.session, network: f.network),
    );
    expect(find.bySemanticsLabel('Opening your session…'), findsOneWidget);
    await tester.runAsync(f.session.restore);
    await settle(tester);
    expect(find.bySemanticsLabel('Opening your session…'), findsNothing);
    // example:begin
    expect(find.text('You have no note yet.'), findsOneWidget);
    // example:end
    await finish(tester);
  });
}
