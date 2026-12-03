import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Texts (UX-1): French and English carry the same keys, every key belongs to
/// a feature (`<feature>…`) or to `common`, every text has a description.
void main() {
  Map<String, Object?> arb(String locale) =>
      jsonDecode(File('lib/l10n/app_$locale.arb').readAsStringSync())
          as Map<String, Object?>;
  Set<String> keys(Map<String, Object?> m) =>
      m.keys.where((k) => !k.startsWith('@')).toSet();

  test('French and English have the same keys', () {
    expect(keys(arb('fr')), keys(arb('en')));
  });

  test('every key is named after its feature, or common', () {
    final features = Directory('lib/features')
        .listSync()
        .whereType<Directory>()
        .map((d) => d.uri.pathSegments.where((s) => s.isNotEmpty).last)
        .toSet();
    final prefixes = {'common', ...features};
    for (final key in keys(arb('en'))) {
      expect(
        prefixes.any((p) => RegExp('^$p[A-Z]').hasMatch(key)),
        isTrue,
        reason: key,
      );
    }
  });

  test('every English text has a description for translators', () {
    final en = arb('en');
    for (final key in keys(en)) {
      expect(
        (en['@$key'] as Map<String, Object?>?)?['description'],
        isA<String>(),
        reason: key,
      );
    }
  });
}
