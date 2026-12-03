// `make remove-example` (D8): removes the example module notes from the app,
// all or nothing. Every file to change is checked first; nothing is touched
// when one is missing, when its markers are not paired in order, or when the
// file, once its blocks are removed, would still refer to the example.
//
//   dart run tool/remove_example.dart [--check]
//
// --check: only checks, changes nothing (make remove-example runs it before
// touching the contract or the app).
import 'dart:convert';
import 'dart:io';

/// Folders and files of the example, removed whole.
const removed = ['lib/features/notes', 'test/features/notes'];

/// Files whose `// example:begin` … `// example:end` blocks are removed, and
/// whose `// example:replace <value>` lines take the value given.
const edited = [
  'lib/app/router.dart',
  'lib/app/shell.dart',
  'test/app/app_test.dart',
  'e2e/pair_test.dart',
];

/// Texts of the example in the ARB files.
const arbs = ['lib/l10n/app_en.arb', 'lib/l10n/app_fr.arb'];

final _blocks = RegExp(r'[ \t]*// example:begin\n[\s\S]*?// example:end\n');
final _replace = RegExp(
  r'^(.*?)(\S+);(\s*)// example:replace (.+)$',
  multiLine: true,
);

/// [text] without its example blocks, its replaced values put in place.
String withoutExample(String text) => text
    .replaceAll(_blocks, '')
    .replaceAllMapped(_replace, (m) => '${m[1]}${m[4]};');

/// What is wrong with the markers of [text], or null: every `example:begin`
/// closed by an `example:end` before the next one, at least one block.
String? markersProblem(String text) {
  var open = false;
  var blocks = 0;
  for (final line in text.split('\n')) {
    switch (line.trim()) {
      case '// example:begin':
        if (open) return 'an example:begin inside another block';
        open = true;
      case '// example:end':
        if (!open) return 'an example:end without its example:begin';
        open = false;
        blocks += 1;
    }
  }
  if (open) return 'an example:begin without its example:end';
  if (blocks == 0) return 'no example block';
  return null;
}

/// References to the example that [text] would keep.
final _leftovers = RegExp(
  r'package:app/features/notes/|\bNotes?[A-Z]\w*|\bl10n\.notes\w*',
);

void main(List<String> args) {
  final problems = <String>[
    for (final path in [...edited, ...arbs])
      if (!File(path).existsSync()) '$path is missing',
  ];
  for (final path in edited) {
    if (!File(path).existsSync()) continue;
    final text = File(path).readAsStringSync();
    final markers = markersProblem(text);
    if (markers != null) {
      problems.add('$path holds $markers');
      continue;
    }
    final left = _leftovers.firstMatch(withoutExample(text));
    if (left != null) {
      problems.add('$path would still refer to the example (${left[0]})');
    }
  }
  if (problems.isNotEmpty) {
    for (final problem in problems) {
      stderr.writeln('remove-example: $problem; nothing was removed');
    }
    exitCode = 1;
    return;
  }
  if (args.contains('--check')) {
    stdout.writeln(
      'remove-example: apps/mobile ready, every file to change is there',
    );
    return;
  }
  for (final path in edited) {
    final file = File(path);
    file.writeAsStringSync(withoutExample(file.readAsStringSync()));
  }
  for (final path in arbs) {
    final file = File(path);
    final map = jsonDecode(file.readAsStringSync()) as Map<String, Object?>;
    map.removeWhere(
      (key, _) => key.startsWith('notes') || key.startsWith('@notes'),
    );
    file.writeAsStringSync(
      '${const JsonEncoder.withIndent('  ').convert(map)}\n',
    );
  }
  // The localisations generated from the former ARB files are stale: they are
  // written again by the next `flutter gen-l10n` (or `flutter pub get`).
  for (final file in Directory('lib/l10n').listSync().whereType<File>()) {
    if (RegExp(r'app_localizations[^/]*\.dart$').hasMatch(file.path)) {
      file.deleteSync();
    }
  }
  for (final path in removed) {
    final entity = FileSystemEntity.typeSync(path);
    if (entity == FileSystemEntityType.directory) {
      Directory(path).deleteSync(recursive: true);
    }
    if (entity == FileSystemEntityType.file) File(path).deleteSync();
  }
  stdout.writeln('remove-example: notes removed from apps/mobile');
}
