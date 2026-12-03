import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Boundaries of the app (ARC-2, rule tech-flutter.md): no feature imports
/// another, the layers depend one way, the generated client stays in data/,
/// a single entry point (ARC-3), virtualised lists and sized images (PRF-4),
/// texts and colours by keys and tokens (UX-1). The checks are those of
/// tool/architecture.dart, also run by `make lint`.
void main() {
  test(
    'lib/ respects the boundaries and the static rules of the app',
    () async {
      final result = await Process.run(
        Platform.isWindows ? 'dart.bat' : 'dart',
        ['run', 'tool/architecture.dart'],
      );
      expect(result.exitCode, 0, reason: '${result.stdout}${result.stderr}');
      expect('${result.stdout}', contains('no violation'));
    },
    timeout: const Timeout(Duration(minutes: 3)),
  );
}
