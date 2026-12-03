import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';

import 'package:app/app/composition.dart';
import 'package:app/core/auth/session.dart';

import 'fakes.dart';

/// The app as lib/app/composition.dart wires it, with a session signed in
/// through the fake provider and the API answered by [api].
Future<
  ({
    List<Override> overrides,
    Session session,
    FakeNetwork network,
    FakeProvider provider,
    MemoryStore store,
    List<String> logs,
  })
>
signedInApp({Handler? api}) async {
  final f = fakeSession(api: api);
  await f.session.restore();
  await f.session.signIn();
  return (
    overrides: compose(testConfig(), session: f.session, network: f.network),
    session: f.session,
    network: f.network,
    provider: f.provider,
    store: f.store,
    logs: f.logs,
  );
}

/// A container for the providers, disposed by the caller.
ProviderContainer containerOf(List<Override> overrides) =>
    ProviderContainer(overrides: overrides, retry: (_, _) => null);

/// One page of a cursor-paginated list of the contract.
Map<String, Object?> pageJson(
  List<Map<String, Object?>> items, [
  String? next,
]) => {'items': items, 'nextCursor': next};

/// [signedInApp] for a widget test: the sign-in runs in real time, outside the
/// simulated clock of the test.
Future<Awaited> signedInAppOf(WidgetTester tester, {Handler? api}) async =>
    (await tester.runAsync(() => signedInApp(api: api)))!;

typedef Awaited = ({
  List<Override> overrides,
  Session session,
  FakeNetwork network,
  FakeProvider provider,
  MemoryStore store,
  List<String> logs,
});
