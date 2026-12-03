import 'package:flutter_test/flutter_test.dart';

import 'package:app/core/api/api_error.dart';
import 'package:app/features/account/data/account_repository.dart';

import '../../../support/app_fixture.dart';
import '../../../support/fakes.dart';

const userId = '6f1c2d3e-4b5a-4c6d-8e7f-9a0b1c2d3e4f';

Map<String, Object?> userJson({List<String> roles = const ['user']}) => {
  'id': userId,
  'issuer': issuer,
  'subject': 'subject-1',
  'roles': roles,
  'createdAt': '2026-10-01T09:00:00Z',
};

void main() {
  test(
    'reads the profile, keeps only its roles and creation date (PRV-1)',
    () async {
      final app = await signedInApp(api: (_) => Reply.json(200, userJson()));
      final container = containerOf(app.overrides);
      addTearDown(container.dispose);
      final account = await container.read(accountRepositoryProvider).me();
      expect(account.roles, ['user']);
      expect(account.createdAt, DateTime.utc(2026, 10, 1, 9));
    },
  );

  test('deletes the account with DELETE /v1/me', () async {
    final app = await signedInApp(api: (_) => const Reply(204));
    final container = containerOf(app.overrides);
    addTearDown(container.dispose);
    await container.read(accountRepositoryProvider).deleteMe();
    final sent = app.network.requests.last;
    expect((sent.method, sent.uri.path), ('DELETE', '/v1/me'));
  });

  test('an error becomes an ApiError', () async {
    final app = await signedInApp(
      api: (_) => Reply.problem(429, 'rate_limited'),
    );
    final container = containerOf(app.overrides);
    addTearDown(container.dispose);
    await expectLater(
      container.read(accountRepositoryProvider).me(),
      throwsA(isA<ApiError>()),
    );
  });
}
