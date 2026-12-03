// Inventory of the native Android libraries the app embeds (SEC-6,
// MASVS-CODE-3): reads the dependency tree Gradle resolved for the release
// runtime classpath of a profile, and writes it in the format of a Gradle lock
// file, which osv-scanner checks against the known vulnerabilities (Maven).
// Project modules (the plugins themselves) are left out: their Dart side is
// in pubspec.lock, their native libraries are listed here.
//
//   (cd android && ./gradlew -q :app:dependencies --configuration <profile>ReleaseRuntimeClasspath) > tree.txt
//   dart run tool/android_dependencies.dart tree.txt <profile>ReleaseRuntimeClasspath > gradle.lockfile
import 'dart:io';

void main(List<String> args) {
  if (args.length != 2) {
    stderr.writeln(
      'usage: dart run tool/android_dependencies.dart <gradle dependencies output> <configuration>',
    );
    exitCode = 2;
    return;
  }
  final modules = androidModules(File(args[0]).readAsStringSync());
  if (modules.isEmpty) {
    stderr.writeln(
      'android-dependencies: no library in ${args[0]}; the inventory would be empty',
    );
    exitCode = 1;
    return;
  }
  stdout
    ..writeln(
      '# Native Android libraries of the app, written by tool/android_dependencies.dart',
    )
    ..writeln(
      '# from the Gradle resolution of ${args[1]}: read by osv-scanner (make build).',
    );
  for (final module in modules) {
    stdout.writeln('$module=${args[1]}');
  }
  stdout.writeln('empty=');
}

/// The resolved `group:artifact:version` of the tree, sorted, without project
/// modules nor constraints.
List<String> androidModules(String tree) {
  final line = RegExp(
    r'^[\s|]*[+\\]--- ([A-Za-z0-9_.\-]+):([A-Za-z0-9_.\-]+)(?::([^\s]+))?(?: -> ([^\s]+))?(.*)$',
  );
  final found = <String>{};
  for (final text in tree.split('\n')) {
    if (text.contains('--- project ')) continue;
    final m = line.firstMatch(text);
    if (m == null) continue;
    final rest = m[5] ?? '';
    if (rest.contains('(c)') ||
        rest.contains('(n)') ||
        rest.contains('FAILED')) {
      continue;
    }
    final version =
        m[4] ?? RegExp(r' -> ([^\s]+)').firstMatch(rest)?[1] ?? m[3];
    if (version == null || version.contains('{') || version.contains('[')) {
      continue;
    }
    found.add('${m[1]}:${m[2]}:$version');
  }
  return found.toList()..sort();
}
