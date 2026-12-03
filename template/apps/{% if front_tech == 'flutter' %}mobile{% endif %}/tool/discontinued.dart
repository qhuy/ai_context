// Discontinued packages (rule tech-flutter.md, SEC-6): reads the reports of
// `pub outdated --json --show-all` and fails on any discontinued package,
// direct or transitive, unless tool/discontinued-allowed.json names it with
// the reason it cannot be avoided. An exception that no longer matches a
// discontinued package fails too, so that it is removed.
//
//   dart run tool/discontinued.dart <outdated.json>...
import 'dart:convert';
import 'dart:io';

const allowedPath = 'tool/discontinued-allowed.json';

void main(List<String> reports) {
  final allowed = (jsonDecode(
    File(allowedPath).readAsStringSync(),
  ) as Map<String, Object?>).map((name, reason) => MapEntry(name, '$reason'));
  final found = <String, String>{};
  for (final report in reports) {
    final packages = (jsonDecode(
      File(report).readAsStringSync(),
    ) as Map<String, Object?>)['packages'];
    for (final entry
        in (packages as List<Object?>? ?? const [])
            .whereType<Map<String, Object?>>()) {
      if (entry['isDiscontinued'] == true) {
        final current = entry['current'];
        final version = current is Map<String, Object?>
            ? '${current['version']}'
            : '?';
        found['${entry['package']}'] = '$version (${entry['kind']})';
      }
    }
  }
  var ok = true;
  for (final MapEntry(key: name, value: detail) in found.entries) {
    final reason = allowed[name];
    if (reason == null) {
      stderr.writeln(
        'audit: $name $detail is discontinued; replace it (rule tech-flutter.md)',
      );
      ok = false;
    } else {
      stdout.writeln('audit: $name $detail is discontinued, accepted: $reason');
    }
  }
  for (final name in allowed.keys.where((n) => !found.containsKey(n))) {
    stderr.writeln(
      'audit: $name is no longer discontinued here; remove it from $allowedPath',
    );
    ok = false;
  }
  if (ok && found.isEmpty) stdout.writeln('audit: no discontinued package');
  exitCode = ok ? 0 : 1;
}
