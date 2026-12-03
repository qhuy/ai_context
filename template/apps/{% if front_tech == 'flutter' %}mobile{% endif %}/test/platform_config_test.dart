import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Settings of the native projects (MASVS-PRIVACY-1, MASVS-STORAGE-2,
/// MASVS-NETWORK-1, MASVS-PLATFORM-1, EXP-2), read from the files the stores
/// receive.
void main() {
  final manifest = File('android/app/src/main/AndroidManifest.xml')
      .readAsStringSync();
  final plist = File('ios/Runner/Info.plist').readAsStringSync();
  final gradle = File('android/app/build.gradle.kts').readAsStringSync();

  test('asks for no permission but the network (MASVS-PRIVACY-1)', () {
    final permissions = RegExp(r'uses-permission android:name="([^"]+)"')
        .allMatches(manifest)
        .map((m) => m[1])
        .toList();
    expect(permissions, ['android.permission.INTERNET']);
    expect(
      RegExp(r'<key>NS[A-Za-z]+UsageDescription</key>').hasMatch(plist),
      isFalse,
    );
  });

  test('no backup nor device transfer of the app data (MASVS-STORAGE-2)', () {
    expect(manifest, contains('android:allowBackup="false"'));
    expect(manifest, contains('android:fullBackupContent="false"'));
    final rules = File('android/app/src/main/res/xml/data_extraction_rules.xml')
        .readAsStringSync();
    expect(rules, isNot(contains('<include')));
    const domains = {
      'root', 'file', 'database', 'sharedpref', 'external', //
      'device_root', 'device_file', 'device_database', 'device_sharedpref',
    };
    for (final section in ['cloud-backup', 'device-transfer']) {
      final body = RegExp(
        '<$section>(.*?)</$section>',
        dotAll: true,
      ).firstMatch(rules)?[1];
      expect(body, isNotNull, reason: section);
      final excluded = RegExp(r'<exclude domain="([a-z_]+)"\s*/>')
          .allMatches(body!)
          .map((m) => m[1])
          .toSet();
      expect(excluded, domains, reason: section);
    }
  });

  test('plain HTTP refused but in the development profile, towards this machine (MASVS-NETWORK-1)', () {
    expect(
      manifest,
      contains('android:networkSecurityConfig="@xml/network_security_config"'),
    );
    final main = File(
      'android/app/src/main/res/xml/network_security_config.xml',
    ).readAsStringSync();
    expect(main, contains('cleartextTrafficPermitted="false"'));
    expect(main, isNot(contains('cleartextTrafficPermitted="true"')));
    final development = File(
      'android/app/src/development/res/xml/network_security_config.xml',
    ).readAsStringSync();
    final hosts = RegExp(r'<domain[^>]*>([^<]+)</domain>')
        .allMatches(development)
        .map((m) => m[1])
        .toSet();
    expect(hosts, {'localhost', '127.0.0.1', '10.0.2.2'});
    expect(Directory('android/app/src/preview/res/xml').existsSync(), isFalse);
    expect(plist, isNot(contains('NSAllowsArbitraryLoads')));
  });

  test('the scheme of the app serves the sign-in redirect only, the same everywhere (MASVS-PLATFORM-1)', () {
    final scheme = RegExp(
      r'manifestPlaceholders\["appAuthRedirectScheme"\] = "([^"]+)"',
    ).firstMatch(gradle)![1]!;
    expect(
      RegExp('<string>${RegExp.escape(scheme)}</string>')
          .allMatches(plist)
          .length,
      1,
    );
    for (final profile in ['development', 'preview', 'production']) {
      final config = jsonDecode(
        File('config/$profile.json').readAsStringSync(),
      ) as Map<String, Object?>;
      expect(config['REDIRECT_SCHEME'], scheme, reason: profile);
      expect(config['APP_PROFILE'], profile);
    }
    expect(
      RegExp(r'<intent-filter[\s\S]*?<data android:scheme').hasMatch(manifest),
      isFalse,
    );
  });

  test('three build profiles, the runtime pinned (EXP-2)', () {
    for (final profile in ['development', 'preview', 'production']) {
      expect(gradle, contains('create("$profile")'));
    }
    expect(jsonDecode(File('.fvmrc').readAsStringSync()), {
      'flutter': '3.50.1',
    });
    expect(
      File('pubspec.yaml').readAsStringSync(),
      contains('flutter: 3.50.1'),
    );
    expect(
      File('Dockerfile.toolchain').readAsStringSync(),
      contains('ARG FLUTTER_VERSION=3.50.1'),
    );
  });
}
