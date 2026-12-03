// Coverage threshold of the Flutter front (QLT-2): at least [minimum] % of
// the lines of the business logic (lib/features/*/application, data, domain)
// and of the session (lib/core/auth), each measured apart, read from
// coverage/lcov.info written by `flutter test --coverage`. A file of these
// perimeters that no test loads is missing from the report and fails the
// check: it would hide untested lines.
//
//   dart run tool/coverage.dart [coverage/lcov.info] [--min=80]
import 'dart:io';

const minimumDefault = 80.0;

void main(List<String> args) {
  final report = args.firstWhere(
    (a) => !a.startsWith('--'),
    orElse: () => 'coverage/lcov.info',
  );
  final minArg = args.where((a) => a.startsWith('--min='));
  final minimum = minArg.isEmpty
      ? minimumDefault
      : double.parse(minArg.single.substring(6));
  final result = checkCoverage(File(report), Directory('lib'), minimum);
  for (final line in result.lines) {
    stdout.writeln(line);
  }
  exitCode = result.ok ? 0 : 1;
}

/// A perimeter of the threshold: its name and whether a path belongs to it.
typedef Perimeter = ({String name, bool Function(String path) contains});

final List<Perimeter> perimeters = [
  (
    name: 'business logic (lib/features/*/application, data, domain)',
    contains: (path) =>
        RegExp(r'^lib/features/[^/]+/(application|data|domain)/')
            .hasMatch(path),
  ),
  (
    name: 'session (lib/core/auth)',
    contains: (path) => path.startsWith('lib/core/auth/'),
  ),
];

({bool ok, List<String> lines}) checkCoverage(
  File report,
  Directory lib,
  double minimum,
) {
  final lines = <String>[];
  if (!report.existsSync()) {
    return (
      ok: false,
      lines: [
        'coverage: ${report.path} is missing; run flutter test --coverage',
      ],
    );
  }
  // Lines found and hit per file of the report (paths relative to the app).
  final files = <String, ({int found, int hit})>{};
  String? current;
  final found = <String, Set<int>>{};
  final hit = <String, Set<int>>{};
  for (final raw in report.readAsLinesSync()) {
    if (raw.startsWith('SF:')) {
      final path = raw.substring(3).replaceAll(r'\', '/');
      final index = path.lastIndexOf('lib/');
      current = index < 0 ? path : path.substring(index);
      found.putIfAbsent(current, () => {});
      hit.putIfAbsent(current, () => {});
    } else if (raw.startsWith('DA:') && current != null) {
      final parts = raw.substring(3).split(',');
      final line = int.parse(parts[0]);
      found[current]!.add(line);
      if (int.parse(parts[1]) > 0) hit[current]!.add(line);
    } else if (raw == 'end_of_record') {
      current = null;
    }
  }
  for (final path in found.keys) {
    files[path] = (found: found[path]!.length, hit: hit[path]!.length);
  }
  final sources =
      lib
          .listSync(recursive: true)
          .whereType<File>()
          .map((f) => f.path.replaceAll(r'\', '/'))
          .map((p) => p.substring(p.lastIndexOf('lib/')))
          .where((p) => p.endsWith('.dart') && !p.endsWith('.g.dart'))
          .toList()
        ..sort();
  var ok = true;
  for (final perimeter in perimeters) {
    final members = sources.where(perimeter.contains).toList();
    if (members.isEmpty) {
      lines.add('coverage: ${perimeter.name}: no file, nothing measured');
      ok = false;
      continue;
    }
    final missing = members.where((p) => !files.containsKey(p)).toList();
    for (final path in missing) {
      lines.add(
        'coverage: $path is loaded by no test (absent from the report)',
      );
    }
    if (missing.isNotEmpty) ok = false;
    var total = 0;
    var covered = 0;
    for (final path in members.where(files.containsKey)) {
      total += files[path]!.found;
      covered += files[path]!.hit;
    }
    final percent = total == 0 ? 100.0 : covered * 100 / total;
    final enough = percent >= minimum;
    if (!enough) ok = false;
    lines.add(
      'coverage: ${perimeter.name}: ${percent.toStringAsFixed(1)} % of $total lines '
      '(minimum ${minimum.toStringAsFixed(0)} %)${enough ? '' : ' — below the threshold'}',
    );
  }
  return (ok: ok, lines: lines);
}
