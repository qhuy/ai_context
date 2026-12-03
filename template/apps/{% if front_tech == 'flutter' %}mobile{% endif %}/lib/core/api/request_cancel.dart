import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Cancels the requests a provider sent once it is disposed (screen left,
/// session ended): the HTTP exchange stops, its late answer is never read.
/// The data layer hands [token] to the generated client.
final class RequestCancel {
  RequestCancel.of(Ref ref) {
    ref.onDispose(() => token.cancel('provider disposed'));
  }

  /// For the generated client only (`cancelToken:`).
  final CancelToken token = CancelToken();

  bool get isCancelled => token.isCancelled;
}
