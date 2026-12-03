import 'package:flutter_test/flutter_test.dart';

import 'package:app/core/logging/logger.dart';

void main() {
  test('writes the event and its stable codes only', () {
    final lines = <String>[];
    AppLogger(lines.add).event('api_error', code: '503', requestId: 'req-7');
    expect(lines, ['api_error code=503 request=req-7']);
  });

  test('never writes a token nor an e-mail address (PRV-1)', () {
    final lines = <String>[];
    final logger = AppLogger(lines.add);
    // Built here, so that no token-like text is written in the repository.
    final token = [
      'eyJhbGciOiJSUzI1NiJ9',
      'eyJzdWIiOiJhbGljZSJ9',
      'c2lnbmF0dXJl',
    ].join('.');
    logger.event('debug Bearer $token for alice@example.test');
    expect(lines.single, isNot(contains('eyJ')));
    expect(lines.single, isNot(contains('alice@example.test')));
    expect(lines.single, contains('[redacted]'));
  });
}
