import 'package:api_client/api_client.dart' show ApiClient;
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/misc.dart' show Override;

import 'package:app/core/api/api_providers.dart';
import 'package:app/core/api/session_adapter.dart';
import 'package:app/core/auth/auth_providers.dart';
import 'package:app/core/auth/authorization_agent.dart';
import 'package:app/core/auth/oidc.dart';
import 'package:app/core/auth/session.dart';
import 'package:app/core/config/app_config.dart';
import 'package:app/core/logging/logger.dart';
import 'package:app/core/storage/secure_store.dart';

/// The single place where the dependencies are built and wired (ARC-3):
/// main.dart passes its result to the ProviderScope. Tests and the scenario
/// of the pair build their own [Session] and give it here.
List<Override> compose(
  AppConfig config, {
  Session? session,
  HttpClientAdapter? network,
  AppLogger logger = const AppLogger(),
}) {
  final identity = Dio(
    BaseOptions(
      connectTimeout: Session.providerTimeout,
      receiveTimeout: Session.providerTimeout,
      sendTimeout: Session.providerTimeout,
      followRedirects: false,
      validateStatus: (_) => true,
    ),
  );
  if (network != null) identity.httpClientAdapter = network;
  final active =
      session ??
      Session(
        config: config,
        agent: SystemBrowserAgent(),
        store: DeviceSecureStore(),
        oidc: OidcClient(http: identity),
        logger: logger,
      );
  final api = Dio(
    BaseOptions(
      baseUrl: config.apiBaseUrl.toString().replaceFirst(RegExp(r'/+$'), ''),
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 30),
      followRedirects: false,
    ),
  );
  api.httpClientAdapter = SessionAdapter(
    inner: network ?? HttpClientAdapter(),
    transport: active,
    logger: logger,
  );
  return [
    sessionProvider.overrideWithValue(active),
    apiClientProvider.overrideWithValue(
      ApiClient(dio: api, interceptors: const []),
    ),
  ];
}
