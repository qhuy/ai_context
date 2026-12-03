// Known vulnerabilities of the Flutter SDK pinned by .fvmrc: framework, engine
// and Dart (SEC-6, MASVS-CODE-3). Asks OSV (https://osv.dev, which gathers the
// GitHub advisories, such as those of dart-lang/sdk) every way it indexes them:
// the Pub package `flutter` at this version, the Git tags of flutter/flutter
// and dart-lang/sdk, and the revisions of the framework, of the engine and of
// Dart given by `flutter --version --machine`. Fails on any advisory. The
// native Android artifacts of the engine (io.flutter) are also in the
// inventory that `make build` gives to osv-scanner.
//
//   dart run tool/flutter_advisories.dart
//   dart run tool/flutter_advisories.dart --flutter=<version> --dart=<version>
//   dart run tool/flutter_advisories.dart ... --response=<file>
//
// --flutter, --dart: asks about these versions instead of the installed SDK
// (tags only). --response: reads a recorded OSV answer instead of asking OSV.
import 'dart:convert';
import 'dart:io';

const _endpoint = 'https://api.osv.dev/v1/querybatch';

/// One way of asking OSV, and what it is about.
typedef Ask = ({String about, Map<String, Object?> query});

Future<void> main(List<String> args) async {
  String? option(String name) => args
      .where((a) => a.startsWith('--$name='))
      .map((a) => a.substring(name.length + 3))
      .firstOrNull;
  final List<Ask> asks;
  try {
    asks = option('flutter') != null || option('dart') != null
        ? asksFor(flutter: option('flutter'), dart: option('dart'))
        : await _installedAsks();
  } on StateError catch (error) {
    stderr.writeln('flutter-advisories: ${error.message}');
    exitCode = 1;
    return;
  }
  final recorded = option('response');
  final String answer;
  try {
    answer = recorded != null
        ? File(recorded).readAsStringSync()
        : await _post(asks);
  } on Exception catch (error) {
    stderr.writeln(
      'flutter-advisories: OSV could not be asked (${error.runtimeType}); '
      'the check needs the network, like osv-scanner',
    );
    exitCode = 1;
    return;
  }
  final found = advisoriesIn(answer, asks);
  if (found == null) {
    stderr.writeln('flutter-advisories: unreadable answer of OSV');
    exitCode = 1;
    return;
  }
  if (found.isEmpty) {
    stdout.writeln(
      'flutter-advisories: no known vulnerability in OSV for '
      '${asks.map((a) => a.about).join(', ')}',
    );
    return;
  }
  for (final line in found) {
    stderr.writeln(
      'flutter-advisories: $line; upgrade Flutter '
      '(.fvmrc, pubspec.yaml, Dockerfile.toolchain)',
    );
  }
  exitCode = 1;
}

/// The questions to OSV for the given versions and revisions.
List<Ask> asksFor({
  String? flutter,
  String? dart,
  Map<String, String> revisions = const {},
}) => [
  if (flutter != null) ...[
    (
      about: 'Flutter $flutter (Pub package flutter)',
      query: {
        'package': {'name': 'flutter', 'ecosystem': 'Pub'},
        'version': flutter,
      },
    ),
    (
      about: 'Flutter $flutter (github.com/flutter/flutter)',
      query: {
        'package': {
          'name': 'https://github.com/flutter/flutter',
          'ecosystem': 'GIT',
        },
        'version': flutter,
      },
    ),
  ],
  if (dart != null)
    (
      about: 'Dart $dart (github.com/dart-lang/sdk)',
      query: {
        'package': {
          'name': 'https://github.com/dart-lang/sdk',
          'ecosystem': 'GIT',
        },
        'version': dart,
      },
    ),
  for (final MapEntry(:key, :value) in revisions.entries)
    (about: '$key revision $value', query: {'commit': value}),
];

/// One line per advisory found, naming what it affects; null when [answer] is
/// not an answer of OSV to [asks]: one object per question, whose `vulns`,
/// when present, is a list of advisories that each have an identifier.
/// Anything else fails the check rather than passing for "no advisory".
List<String>? advisoriesIn(String answer, List<Ask> asks) {
  try {
    final value = jsonDecode(answer);
    if (value is! Map<String, Object?>) return null;
    final results = value['results'];
    if (results is! List<Object?> || results.length != asks.length) return null;
    final found = <String>[];
    for (var i = 0; i < asks.length; i++) {
      final result = results[i];
      if (result is! Map<String, Object?>) return null;
      if (!result.containsKey('vulns')) continue;
      final vulns = result['vulns'];
      if (vulns is! List<Object?>) return null;
      for (final vuln in vulns) {
        if (vuln is! Map<String, Object?>) return null;
        final id = vuln['id'];
        if (id is! String || id.isEmpty) return null;
        found.add('${asks[i].about} is affected by $id');
      }
    }
    return found;
  } on FormatException {
    return null;
  }
}

Future<List<Ask>> _installedAsks() async {
  final pinned = jsonDecode(File('.fvmrc').readAsStringSync());
  final version = pinned is Map<String, Object?> ? pinned['flutter'] : null;
  if (version is! String) throw StateError('no Flutter version in .fvmrc');
  final run = await Process.run('flutter', ['--version', '--machine']);
  final machine = jsonDecode('${run.stdout}');
  if (run.exitCode != 0 || machine is! Map<String, Object?>) {
    throw StateError('flutter --version --machine failed');
  }
  if (machine['frameworkVersion'] != version) {
    throw StateError(
      'the Flutter here is ${machine['frameworkVersion']}, not the $version '
      'of .fvmrc',
    );
  }
  final revisionFile = File(
    '${machine['flutterRoot']}/bin/cache/dart-sdk/revision',
  );
  final dartRevision = revisionFile.existsSync()
      ? revisionFile.readAsStringSync().trim()
      : null;
  return asksFor(
    flutter: version,
    dart: '${machine['dartSdkVersion']}'.split(' ').first,
    revisions: {
      if (machine['frameworkRevision'] case final String r) 'framework': r,
      if (machine['engineRevision'] case final String r) 'engine': r,
      'Dart': ?dartRevision,
    },
  );
}

Future<String> _post(List<Ask> asks) async {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 20);
  try {
    final request = await client.postUrl(Uri.parse(_endpoint));
    request.headers.contentType = ContentType.json;
    request.write(
      jsonEncode({
        'queries': [for (final ask in asks) ask.query],
      }),
    );
    final response = await request.close().timeout(const Duration(seconds: 30));
    final body = await response.transform(utf8.decoder).join();
    if (response.statusCode != 200) {
      throw HttpException('status ${response.statusCode}');
    }
    return body;
  } finally {
    client.close();
  }
}
