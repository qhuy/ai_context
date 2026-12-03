import 'package:api_client/api_client.dart' as api;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:app/core/api/api_error.dart';
import 'package:app/core/api/api_providers.dart';
import 'package:app/core/api/request_cancel.dart';
import 'package:app/features/account/domain/account.dart';

/// The account through the generated client (`GET` and `DELETE /v1/me`).
final class AccountRepository {
  const AccountRepository(this._client);

  final api.ApiClient _client;

  /// The profile; [cancel] stops the request when its reader goes away.
  Future<Account> me({RequestCancel? cancel}) async {
    final user = await apiData(
      _client.getAccountApi().getMe(cancelToken: cancel?.token),
    );
    return Account(roles: user.roles.toList(), createdAt: user.createdAt);
  }

  Future<void> deleteMe() => apiDone(_client.getAccountApi().deleteMe());
}

final accountRepositoryProvider = Provider<AccountRepository>(
  (ref) => AccountRepository(ref.watch(apiClientProvider)),
);
