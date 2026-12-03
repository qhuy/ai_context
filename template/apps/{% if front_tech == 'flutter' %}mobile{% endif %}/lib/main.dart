import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:app/app/app.dart';
import 'package:app/app/composition.dart';
import 'package:app/core/auth/auth_providers.dart';
import 'package:app/core/config/app_config.dart';

/// Entry point (ARC-3): the configuration is read and validated, the
/// dependencies are wired once (lib/app/composition.dart), the stored session
/// is read, then the app starts.
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final container = ProviderContainer(
    overrides: compose(AppConfig.fromEnvironment()),
    retry: (_, _) => null,
  );
  unawaited(container.read(sessionProvider).restore());
  runApp(UncontrolledProviderScope(container: container, child: const App()));
}
