// Checks the Android manifest of the built app, merged with the manifests of
// the plugins (MASVS-PLATFORM-1, MASVS-PRIVACY-1, MASVS-STORAGE-2): the source
// manifest does not show what the plugins add, the merged one does.
//
// - entry points open to other apps: the launcher activity (MAIN, LAUNCHER),
//   the sign-in redirect of AppAuth on the scheme of the profile only, and
//   components only the system may call (permission android.permission.DUMP);
//   any other exported activity, service, receiver or provider is refused;
// - permissions: the network, and the signature permission Android declares
//   for the receivers of the app itself; any other one is refused;
// - no backup nor device transfer, cleartext traffic by the network security
//   configuration only.
//
//   dart run tool/check_manifest.dart --profile <profile>
//   dart run tool/check_manifest.dart <AndroidManifest.xml> config/<profile>.json
import 'dart:convert';
import 'dart:io';

void main(List<String> args) {
  final String manifestPath;
  final String configPath;
  if (args.length == 2 && args.first == '--profile') {
    final profile = args[1];
    final found = _mergedManifest(profile);
    if (found == null) {
      stderr.writeln(
        'check-manifest: no merged manifest of the profile $profile under '
        'build/app/intermediates/merged_manifests; run make build first',
      );
      exitCode = 1;
      return;
    }
    manifestPath = found;
    configPath = 'config/$profile.json';
  } else if (args.length == 2) {
    manifestPath = args[0];
    configPath = args[1];
  } else {
    stderr.writeln(
      'usage: dart run tool/check_manifest.dart --profile <profile> | '
      '<AndroidManifest.xml> config/<profile>.json',
    );
    exitCode = 2;
    return;
  }
  final config =
      jsonDecode(File(configPath).readAsStringSync()) as Map<String, Object?>;
  final scheme = '${config['REDIRECT_SCHEME']}';
  final problems = checkManifest(
    File(manifestPath).readAsStringSync(),
    scheme: scheme,
  );
  if (problems.isEmpty) {
    stdout.writeln(
      'check-manifest: $manifestPath: entry points (launcher, sign-in '
      'redirect on $scheme, system-only components), network permission, '
      'no backup',
    );
    return;
  }
  for (final problem in problems) {
    stderr.writeln('check-manifest: $manifestPath: $problem');
  }
  exitCode = 1;
}

/// The violations of [manifest]; empty when it is accepted.
List<String> checkManifest(String manifest, {required String scheme}) {
  final problems = <String>[];
  final package = RegExp(r'\bpackage="([^"]+)"').firstMatch(manifest)?[1];
  if (package == null) return ['no package attribute: not a merged manifest'];

  const network = 'android.permission.INTERNET';
  final ownReceivers = '$package.DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION';
  final permissions = RegExp(
    r'<uses-permission(?:-sdk-23)?\b[^>]*android:name="([^"]+)"',
  ).allMatches(manifest).map((m) => m[1]!);
  for (final permission in permissions) {
    if (permission != network && permission != ownReceivers) {
      problems.add('permission $permission not allowed (MASVS-PRIVACY-1)');
    }
  }

  final application = RegExp(r'<application\b([^>]*)>')
      .firstMatch(manifest)?[1];
  if (application == null) {
    problems.add('no application element');
  } else {
    final attributes = _attributes(application);
    const expected = {
      'allowBackup': 'false',
      'fullBackupContent': 'false',
      'dataExtractionRules': '@xml/data_extraction_rules',
      'networkSecurityConfig': '@xml/network_security_config',
    };
    expected.forEach((name, value) {
      if (attributes[name] != value) {
        problems.add(
          'application android:$name is ${attributes[name] ?? 'absent'}, '
          'expected $value (MASVS-STORAGE-2, MASVS-NETWORK-1)',
        );
      }
    });
    if (attributes['usesCleartextTraffic'] == 'true') {
      problems.add('application android:usesCleartextTraffic="true"');
    }
  }

  final components = RegExp(
    r'<(activity-alias|activity|service|receiver|provider)\b([^>]*?)(/>|>(.*?)</\1>)',
    dotAll: true,
  );
  for (final match in components.allMatches(manifest)) {
    final kind = match[1]!;
    final attributes = _attributes(match[2]!);
    final body = match[4] ?? '';
    final filters = RegExp(
      r'<intent-filter\b[^>]*>(.*?)</intent-filter>',
      dotAll: true,
    ).allMatches(body).map((m) => m[1]!).toList();
    final exported =
        attributes['exported'] == 'true' ||
        (attributes['exported'] == null && filters.isNotEmpty);
    if (!exported) continue;
    final name = attributes['name'] ?? '?';
    if (kind == 'activity' && name.endsWith('.MainActivity')) {
      final launcherOnly = filters.every(
        (f) =>
            f.contains('android.intent.action.MAIN') &&
            f.contains('android.intent.category.LAUNCHER') &&
            !f.contains('<data'),
      );
      if (!launcherOnly) {
        problems.add('$name: an intent filter other than the launcher');
      }
      continue;
    }
    if (kind == 'activity' &&
        name == 'net.openid.appauth.RedirectUriReceiverActivity') {
      final data = filters.isEmpty
          ? const <Map<String, String>>[]
          : RegExp(r'<data\b([^>]*)/?>')
                .allMatches(filters.join())
                .map((m) => _attributes(m[1]!))
                .toList();
      final redirectOnly =
          filters.length == 1 &&
          filters.single.contains('android.intent.action.VIEW') &&
          data.length == 1 &&
          data.single.length == 1 &&
          data.single['scheme'] == scheme;
      if (!redirectOnly) {
        problems.add(
          '$name: the sign-in redirect must accept the scheme $scheme only '
          '(MASVS-PLATFORM-1)',
        );
      }
      continue;
    }
    if (attributes['permission'] == 'android.permission.DUMP') continue;
    problems.add('exported $kind $name: open to other apps (MASVS-PLATFORM-1)');
  }
  return problems;
}

Map<String, String> _attributes(String text) => {
  for (final m in RegExp(r'android:([A-Za-z]+)="([^"]*)"').allMatches(text))
    m[1]!: m[2]!,
};

String? _mergedManifest(String profile) {
  final root = Directory(
    'build/app/intermediates/merged_manifests/${profile}Release',
  );
  if (!root.existsSync()) return null;
  for (final entity in root.listSync(recursive: true)) {
    if (entity is File && entity.path.endsWith('AndroidManifest.xml')) {
      return entity.path;
    }
  }
  return null;
}
